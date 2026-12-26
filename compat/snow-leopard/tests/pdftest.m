#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
#include <stdio.h>
#include <string.h>

#define WIDTH 64
#define HEIGHT 64
#define STRIDE (WIDTH * 4)

static unsigned int pixelCount(const unsigned char *p)
{
    unsigned int n = 0;
    int i;

    for (i = 0; i < WIDTH * HEIGHT; i++) {
        if (p[i*4] || p[i*4+1] ||
            p[i*4+2] || p[i*4+3])
            n++;
    }

    return n;
}

static void testPDF(const char *path)
{
    unsigned char data[HEIGHT * STRIDE];

    CGColorSpaceRef cs;
    CGContextRef ctx;
    CFURLRef url;
    CGPDFDocumentRef doc;
    CGPDFPageRef page;

    memset(data, 0, sizeof(data));

    printf("RRPDF: File: %s\n", path);

    cs = CGColorSpaceCreateDeviceRGB();

    ctx = CGBitmapContextCreate(
        data, WIDTH, HEIGHT, 8, STRIDE, cs,
        kCGImageAlphaPremultipliedLast |
        kCGBitmapByteOrder32Big
    );

    if (!ctx) {
        printf("RRPDF: FAILED creating bitmap context\n");
        CGColorSpaceRelease(cs);
        return;
    }

    printf("RRPDF: Bitmap bits/component=%lu\n",
        (unsigned long)
        CGBitmapContextGetBitsPerComponent(ctx));

    CGContextSetRGBFillColor(ctx, 1, 0, 0, 1);
    CGContextFillRect(ctx, CGRectMake(8, 8, 32, 32));

    printf("RRPDF: Rectangle pixels=%u\n",
        pixelCount(data));

    memset(data, 0, sizeof(data));

    url = CFURLCreateFromFileSystemRepresentation(
        NULL, (const UInt8 *)path, strlen(path), false
    );

    doc = CGPDFDocumentCreateWithURL(url);
    CFRelease(url);

    if (doc) {
        page = CGPDFDocumentGetPage(doc, 1);

        if (page) {
            CGRect box = CGPDFPageGetBoxRect(
                page, kCGPDFMediaBox);

            printf("RRPDF: PDF dimensions=%.2f x %.2f\n",
                box.size.width, box.size.height);

            CGContextSaveGState(ctx);

            CGContextConcatCTM(ctx,
                CGPDFPageGetDrawingTransform(
                    page, kCGPDFMediaBox,
                    CGRectMake(0, 0, WIDTH, HEIGHT),
                    0, true));

            CGContextDrawPDFPage(ctx, page);
            CGContextRestoreGState(ctx);

            printf("RRPDF: CoreGraphics PDF pixels=%u\n",
                pixelCount(data));
        } else {
            printf("RRPDF: FAILED obtaining PDF page\n");
        }

        CGPDFDocumentRelease(doc);
    } else {
        printf("RRPDF: FAILED loading PDF document\n");
    }

    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
}

static void testAppKit(const char *path)
{
    NSString *name =
        [NSString stringWithUTF8String:path];

    NSImage *img =
        [[NSImage alloc] initWithContentsOfFile:name];

    if (!img) {
        printf("RRPDF: FAILED loading NSImage\n");
        return;
    }

    printf("RRPDF: NSImage valid=%d representations=%lu\n",
        [img isValid],
        (unsigned long)[[img representations] count]);

    NSBitmapImageRep *rep =
        [[NSBitmapImageRep alloc]
            initWithBitmapDataPlanes:NULL
            pixelsWide:WIDTH
            pixelsHigh:HEIGHT
            bitsPerSample:8
            samplesPerPixel:4
            hasAlpha:YES
            isPlanar:NO
            colorSpaceName:NSDeviceRGBColorSpace
            bytesPerRow:STRIDE
            bitsPerPixel:32];

    if (rep) {
        memset([rep bitmapData], 0, HEIGHT * STRIDE);

        [NSGraphicsContext saveGraphicsState];

        [NSGraphicsContext setCurrentContext:
            [NSGraphicsContext
                graphicsContextWithBitmapImageRep:rep]];

        [img drawInRect:NSMakeRect(0, 0, WIDTH, HEIGHT)
               fromRect:NSZeroRect
              operation:NSCompositeSourceOver
               fraction:1.0];

        [NSGraphicsContext restoreGraphicsState];

        printf("RRPDF: AppKit PDF pixels=%u\n",
            pixelCount([rep bitmapData]));

        [rep release];
    }

    [img release];
}

int main(int argc, char **argv)
{
    NSAutoreleasePool *pool =
        [[NSAutoreleasePool alloc] init];

    int i;

    setbuf(stdout, NULL);

    printf("RRPDF: Starting CoreGraphics tests\n");

    for (i = 1; i < argc; i++)
        testPDF(argv[i]);

    printf("RRPDF: Initializing AppKit\n");

    NSApplicationLoad();

    for (i = 1; i < argc; i++) {
        printf("RRPDF: AppKit file: %s\n", argv[i]);

        @try {
            testAppKit(argv[i]);
        }
        @catch (NSException *e) {
            printf("RRPDF: AppKit exception: %s\n",
                [[e reason] UTF8String]);
        }
    }

    printf("RRPDF: Finished\n");

    [pool drain];
    return 0;
}
