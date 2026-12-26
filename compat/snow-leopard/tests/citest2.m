#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import <ApplicationServices/ApplicationServices.h>
#include <stdio.h>
#include <string.h>

#define SIZE 64
#define STRIDE (SIZE * 4)

static unsigned char pixels[SIZE * STRIDE];

static void report(const char *label)
{
    int i, n = 0;
    unsigned char *left =
        pixels + 32*STRIDE + 8*4;
    unsigned char *right =
        pixels + 32*STRIDE + 56*4;

    for (i = 0; i < SIZE*SIZE; i++)
        if (pixels[i*4] || pixels[i*4+1] ||
            pixels[i*4+2] || pixels[i*4+3])
            n++;

    printf("RRCI: %s pixels=%d "
           "left RGBA=%u,%u,%u,%u "
           "right RGBA=%u,%u,%u,%u\n",
           label, n,
           left[0], left[1], left[2], left[3],
           right[0], right[1], right[2], right[3]);
}


static void probeImage(const char *label,
                       CIContext *ci,
                       CGContextRef cg,
                       CIImage *image)
{
    char name[128];
    CGRect rect = CGRectMake(0,0,SIZE,SIZE);

    if (!image) {
        printf("RRCI: %s is NULL\\n", label);
        return;
    }

    memset(pixels, 0, sizeof(pixels));

    [ci drawImage:image
          atPoint:CGPointMake(0,0)
         fromRect:rect];

    CGContextFlush(cg);

    snprintf(name, sizeof(name), "%s direct", label);
    report(name);

    CGImageRef result =
        [ci createCGImage:image fromRect:rect];

    printf("RRCI: %s CGImage created=%d\\n",
        label, result != NULL);

    if (result) {
        printf("RRCI: %s CGImage %lu x %lu bpc=%lu bpp=%lu bitmapInfo=0x%x\\n",
            label,
            (unsigned long)CGImageGetWidth(result),
            (unsigned long)CGImageGetHeight(result),
            (unsigned long)CGImageGetBitsPerComponent(result),
            (unsigned long)CGImageGetBitsPerPixel(result),
            (unsigned int)CGImageGetBitmapInfo(result));

        memset(pixels, 0, sizeof(pixels));
        CGContextDrawImage(cg, rect, result);

        snprintf(name, sizeof(name), "%s CGImage", label);
        report(name);

        CGImageRelease(result);
    }
}

int main(int argc, char **argv)
{
    NSAutoreleasePool *pool =
        [[NSAutoreleasePool alloc] init];

    setbuf(stdout, NULL);

    BOOL software = argc > 1 &&
        strcmp(argv[1], "software") == 0;

    printf("RRCI: Starting %s renderer\n",
        software ? "software" : "default");

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();

    CGContextRef cg = CGBitmapContextCreate(
        pixels, SIZE, SIZE, 8, STRIDE, cs,
        kCGImageAlphaPremultipliedLast |
        kCGBitmapByteOrder32Big);

    if (!cg) {
        printf("RRCI: FAILED bitmap context\n");
        return 1;
    }

    NSDictionary *options = software ?
        [NSDictionary dictionaryWithObject:
            [NSNumber numberWithBool:YES]
            forKey:kCIContextUseSoftwareRenderer] : nil;

    CIContext *ci =
        [CIContext contextWithCGContext:cg options:options];

    printf("RRCI: CIContext created=%d\n", ci != nil);

    if (!ci)
        return 1;

    CIFilter *gradient =
        [CIFilter filterWithName:@"CILinearGradient"];

    printf("RRCI: Gradient filter created=%d\n",
        gradient != nil);

    if (!gradient)
        return 1;

    [gradient setDefaults];

    [gradient setValue:[CIVector vectorWithX:0 Y:0]
                forKey:@"inputPoint0"];

    [gradient setValue:[CIVector vectorWithX:64 Y:0]
                forKey:@"inputPoint1"];

    [gradient setValue:
        [CIColor colorWithRed:1 green:0 blue:0 alpha:1]
                forKey:@"inputColor0"];

    [gradient setValue:
        [CIColor colorWithRed:0 green:0 blue:1 alpha:1]
                forKey:@"inputColor1"];

    CIImage *output =
        [gradient valueForKey:@"outputImage"];

    CGRect rect = CGRectMake(0,0,SIZE,SIZE);

    printf("RRCI: Gradient output created=%d\n",
        output != nil);

    if (!output)
        return 1;

    memset(pixels, 0, sizeof(pixels));

    [ci drawImage:output
          atPoint:CGPointMake(0,0)
         fromRect:rect];

    CGContextFlush(cg);
    report("Gradient direct");

    CGImageRef result =
        [ci createCGImage:output fromRect:rect];

    printf("RRCI: Gradient CGImage created=%d\n",
        result != NULL);

    if (result) {
        memset(pixels, 0, sizeof(pixels));
        CGContextDrawImage(cg, rect, result);
        report("Gradient CGImage");
        CGImageRelease(result);
    }

    unsigned char mask[SIZE * STRIDE];
    memset(mask, 0, sizeof(mask));

    CGContextRef mc = CGBitmapContextCreate(
        mask, SIZE, SIZE, 8, STRIDE, cs,
        kCGImageAlphaPremultipliedLast |
        kCGBitmapByteOrder32Big);

    if (mc) {
        CGContextSetRGBFillColor(mc, 1,1,1,1);
        CGContextFillRect(mc, CGRectMake(16,16,32,32));

        CGImageRef maskImage =
            CGBitmapContextCreateImage(mc);

        CIImage *maskCI =
            [CIImage imageWithCGImage:maskImage
                             options:nil];


        memset(pixels, 0, sizeof(pixels));
        CGContextDrawImage(cg, rect, maskImage);
        report("Original mask control");

        probeImage("Imported mask", ci, cg, maskCI);

        CIFilter *composite =
            [CIFilter filterWithName:
                @"CISourceInCompositing"];

        printf("RRCI: Mask=%d compositing filter=%d\n",
            maskCI != nil, composite != nil);

        [composite setDefaults];
        [composite setValue:output forKey:@"inputImage"];
        [composite setValue:maskCI
                     forKey:@"inputBackgroundImage"];

        CIImage *masked =
            [composite valueForKey:@"outputImage"];

        printf("RRCI: Composited image created=%d\n",
            masked != nil);

        if (masked) {
            memset(pixels, 0, sizeof(pixels));

            [ci drawImage:masked
                  atPoint:CGPointMake(0,0)
                 fromRect:rect];

            CGContextFlush(cg);
            report("Masked gradient");
        }


        probeImage("Masked gradient extended", ci, cg, masked);

        CGImageRelease(maskImage);
        CGContextRelease(mc);
    }

    printf("RRCI: Finished\n");

    [pool drain];
    CGContextRelease(cg);
    CGColorSpaceRelease(cs);

    return 0;
}
