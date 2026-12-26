#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <dlfcn.h>

typedef int32_t cl_int;
typedef uint32_t cl_uint;
typedef uint64_t cl_bitfield;
typedef void *cl_platform_id;
typedef void *cl_device_id;
typedef void *cl_context;
typedef void *cl_program;
typedef void *cl_kernel;
typedef void *cl_command_queue;
typedef void *cl_mem;

static cl_int (*clGetPlatformIDs)(
    cl_uint,cl_platform_id *,cl_uint *);

static cl_int (*clGetDeviceIDs)(
    cl_platform_id,cl_bitfield,cl_uint,
    cl_device_id *,cl_uint *);

static cl_int (*clGetDeviceInfo)(
    cl_device_id,cl_uint,size_t,void *,size_t *);

static cl_context (*clCreateContext)(
    const intptr_t *,cl_uint,const cl_device_id *,
    void (*)(const char *,const void *,size_t,void *),
    void *,cl_int *);

static cl_program (*clCreateProgramWithSource)(
    cl_context,cl_uint,const char **,
    const size_t *,cl_int *);

static cl_int (*clBuildProgram)(
    cl_program,cl_uint,const cl_device_id *,
    const char *,void (*)(cl_program,void *),void *);

static cl_int (*clGetProgramBuildInfo)(
    cl_program,cl_device_id,cl_uint,size_t,
    void *,size_t *);

static cl_kernel (*clCreateKernel)(
    cl_program,const char *,cl_int *);

static cl_command_queue (*clCreateCommandQueue)(
    cl_context,cl_device_id,cl_bitfield,cl_int *);

static cl_mem (*clCreateBuffer)(
    cl_context,cl_bitfield,size_t,void *,cl_int *);

static cl_int (*clSetKernelArg)(
    cl_kernel,cl_uint,size_t,const void *);

static cl_int (*clEnqueueNDRangeKernel)(
    cl_command_queue,cl_kernel,cl_uint,
    const size_t *,const size_t *,const size_t *,
    cl_uint,const void *,void *);

static cl_int (*clEnqueueReadBuffer)(
    cl_command_queue,cl_mem,cl_uint,
    size_t,size_t,void *,cl_uint,const void *,void *);

#define LOAD(fn) do { \
    fn = (__typeof__(fn))dlsym(h, #fn); \
    if (!fn) { \
        printf("RRCL: Missing symbol %s\n", #fn); \
        return 1; \
    } \
} while(0)

int main(void)
{
    void *h;
    cl_int err;
    cl_uint n = 0;
    cl_platform_id platform = NULL;
    cl_device_id device = NULL;
    cl_context context;
    cl_program program;
    cl_kernel kernel;
    cl_command_queue queue;
    cl_mem buffer;

    size_t len = 0;
    size_t work = 16;
    int data[16];
    int i;
    char info[1024];

    const char *source =
        "__kernel void rrtest(__global int *out) {"
        "  int i = get_global_id(0);"
        "  out[i] = i + 7;"
        "}";

    setbuf(stdout, NULL);

    h = dlopen(
        "/System/Library/Frameworks/OpenCL.framework/Versions/A/OpenCL",
        RTLD_NOW);

    if (!h) {
        printf("RRCL: dlopen failed: %s\n", dlerror());
        return 1;
    }

    printf("RRCL: OpenCL loaded\n");

    LOAD(clGetDeviceIDs);
    LOAD(clGetDeviceInfo);
    LOAD(clCreateContext);
    LOAD(clCreateProgramWithSource);
    LOAD(clBuildProgram);
    LOAD(clGetProgramBuildInfo);

    clGetPlatformIDs =
        (__typeof__(clGetPlatformIDs))
        dlsym(h,"clGetPlatformIDs");

    if (clGetPlatformIDs) {
        err = clGetPlatformIDs(1,&platform,&n);
        printf("RRCL: Platform result=%d count=%u\n",err,n);

        if (err)
            platform = NULL;
    }

    err = clGetDeviceIDs(platform,2,1,&device,&n);

    printf("RRCL: CPU device result=%d count=%u\n",err,n);
    if (err || !device)
        return 1;

    memset(info,0,sizeof(info));

    if (!clGetDeviceInfo(device,0x102b,
                         sizeof(info),info,NULL))
        printf("RRCL: Device: %s\n",info);

    memset(info,0,sizeof(info));

    if (!clGetDeviceInfo(device,0x102f,
                         sizeof(info),info,NULL))
        printf("RRCL: Version: %s\n",info);

    context = clCreateContext(
        NULL,1,&device,NULL,NULL,&err);

    printf("RRCL: Context result=%d\n",err);
    if (!context || err)
        return 1;

    program = clCreateProgramWithSource(
        context,1,&source,NULL,&err);

    printf("RRCL: Program result=%d\n",err);
    if (!program || err)
        return 1;

    printf("RRCL: Compiling minimal kernel\n");

    err = clBuildProgram(
        program,1,&device,NULL,NULL,NULL);

    printf("RRCL: Build result=%d\n",err);

    if (!clGetProgramBuildInfo(
            program,device,0x1183,0,NULL,&len)
            && len && len < 1048576) {

        char *log = calloc(1,len+1);

        if (log) {
            clGetProgramBuildInfo(
                program,device,0x1183,len,log,NULL);

            printf("RRCL: BUILD LOG BEGIN\n%s\n"
                   "RRCL: BUILD LOG END\n",log);

            free(log);
        }
    }

    if (err)
        return 1;

    LOAD(clCreateKernel);
    LOAD(clCreateCommandQueue);
    LOAD(clCreateBuffer);
    LOAD(clSetKernelArg);
    LOAD(clEnqueueNDRangeKernel);
    LOAD(clEnqueueReadBuffer);

    kernel = clCreateKernel(program,"rrtest",&err);
    printf("RRCL: Kernel result=%d\n",err);
    if (!kernel || err)
        return 1;

    queue = clCreateCommandQueue(context,device,0,&err);
    printf("RRCL: Queue result=%d\n",err);
    if (!queue || err)
        return 1;

    buffer = clCreateBuffer(context,1,sizeof(data),NULL,&err);
    printf("RRCL: Buffer result=%d\n",err);
    if (!buffer || err)
        return 1;

    err = clSetKernelArg(kernel,0,sizeof(buffer),&buffer);
    printf("RRCL: Kernel argument result=%d\n",err);
    if (err)
        return 1;

    err = clEnqueueNDRangeKernel(
        queue,kernel,1,NULL,&work,NULL,0,NULL,NULL);

    printf("RRCL: Execution result=%d\n",err);
    if (err)
        return 1;

    memset(data,0,sizeof(data));

    err = clEnqueueReadBuffer(
        queue,buffer,1,0,sizeof(data),data,0,NULL,NULL);

    printf("RRCL: Readback result=%d\n",err);
    if (err)
        return 1;

    printf("RRCL: Output:");

    for (i=0;i<16;i++)
        printf(" %d",data[i]);

    printf("\n");

    for (i=0;i<16;i++)
        if (data[i] != i+7) {
            printf("RRCL: INCORRECT RESULT\n");
            return 1;
        }

    printf("RRCL: PASS\n");
    return 0;
}
