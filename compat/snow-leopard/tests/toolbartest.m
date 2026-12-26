#import <Cocoa/Cocoa.h>

@interface TestController : NSObject
{
    NSMutableArray *images;
    NSArray *names;
}
- (NSImage *)imageAtIndex:(int)i;
- (NSString *)nameAtIndex:(int)i;
@end

@implementation TestController

- (id)init
{
    self = [super init];

    if (self) {
        NSString *path =
        @"/Applications/App Store.app/Contents/Resources/toolbarFeatured.pdf";

        NSImage *pdf =
            [[NSImage alloc] initWithContentsOfFile:path];

        NSImage *templ = [pdf copy];

        [pdf setTemplate:NO];
        [templ setTemplate:YES];

        NSBitmapImageRep *rep =
            [[NSBitmapImageRep alloc]
                initWithBitmapDataPlanes:NULL
                pixelsWide:64
                pixelsHigh:64
                bitsPerSample:8
                samplesPerPixel:4
                hasAlpha:YES
                isPlanar:NO
                colorSpaceName:NSDeviceRGBColorSpace
                bytesPerRow:256
                bitsPerPixel:32];

        memset([rep bitmapData], 0, 64*256);

        [NSGraphicsContext saveGraphicsState];

        [NSGraphicsContext setCurrentContext:
            [NSGraphicsContext
                graphicsContextWithBitmapImageRep:rep]];

        [pdf drawInRect:NSMakeRect(0,0,64,64)
               fromRect:NSZeroRect
              operation:NSCompositeSourceOver
               fraction:1.0];

        [NSGraphicsContext restoreGraphicsState];

        NSImage *bitmap =
            [[NSImage alloc] initWithSize:NSMakeSize(33,25)];

        [bitmap addRepresentation:rep];
        [bitmap setTemplate:YES];

        images = [[NSMutableArray alloc]
            initWithObjects:pdf, templ, bitmap, nil];

        names = [[NSArray alloc]
            initWithObjects:@"Plain PDF",
                            @"Template PDF",
                            @"Template bitmap", nil];

        NSLog(@"RRTOOL: All three images prepared");
    }

    return self;
}

- (NSImage *)imageAtIndex:(int)i
{
    return [images objectAtIndex:i];
}

- (NSString *)nameAtIndex:(int)i
{
    return [names objectAtIndex:i];
}

- (NSArray *)toolbarAllowedItemIdentifiers:(NSToolbar *)t
{
    return names;
}

- (NSArray *)toolbarDefaultItemIdentifiers:(NSToolbar *)t
{
    return names;
}

- (NSToolbarItem *)toolbar:(NSToolbar *)t
    itemForItemIdentifier:(NSString *)identifier
    willBeInsertedIntoToolbar:(BOOL)flag
{
    NSUInteger index = [names indexOfObject:identifier];

    NSToolbarItem *item =
        [[[NSToolbarItem alloc]
            initWithItemIdentifier:identifier] autorelease];

    [item setLabel:identifier];
    [item setPaletteLabel:identifier];
    [item setImage:[images objectAtIndex:index]];
    [item setTarget:self];
    [item setAction:@selector(clicked:)];

    NSLog(@"RRTOOL: Toolbar item %@", identifier);

    return item;
}

- (void)clicked:(id)sender
{
    NSLog(@"RRTOOL: Toolbar clicked %@", [sender label]);
}

@end

int main(int argc, char **argv)
{
    NSAutoreleasePool *pool =
        [[NSAutoreleasePool alloc] init];

    [NSApplication sharedApplication];

    TestController *controller =
        [[TestController alloc] init];

    NSWindow *win = [[NSWindow alloc]
        initWithContentRect:NSMakeRect(200,200,540,230)
        styleMask:NSTitledWindowMask |
                  NSClosableWindowMask |
                  NSResizableWindowMask |
                  NSMiniaturizableWindowMask
        backing:NSBackingStoreBuffered
        defer:NO];

    [win setTitle:@"ReverseRosetta Image Rendering Test"];

    NSToolbar *toolbar =
        [[NSToolbar alloc] initWithIdentifier:@"RRImageTest"];

    [toolbar setDelegate:controller];
    [toolbar setDisplayMode:NSToolbarDisplayModeIconAndLabel];
    [toolbar setSizeMode:NSToolbarSizeModeRegular];
    [win setToolbar:toolbar];

    int i;

    for (i = 0; i < 3; i++) {
        int x = 20 + i*175;

        NSTextField *label = [[NSTextField alloc]
            initWithFrame:NSMakeRect(x,175,160,25)];

        [label setStringValue:[controller nameAtIndex:i]];
        [label setEditable:NO];
        [label setBezeled:NO];
        [label setDrawsBackground:NO];
        [label setAlignment:NSCenterTextAlignment];

        [[win contentView] addSubview:label];

        NSImageView *view = [[NSImageView alloc]
            initWithFrame:NSMakeRect(x+48,95,64,64)];

        [view setImage:[controller imageAtIndex:i]];
        [view setImageScaling:NSScaleProportionally];

        [[win contentView] addSubview:view];

        NSButton *button = [[NSButton alloc]
            initWithFrame:NSMakeRect(x+30,22,100,50)];

        [button setImage:[controller imageAtIndex:i]];
        [button setImagePosition:NSImageOnly];
        [button setBezelStyle:NSRoundedBezelStyle];

        [[win contentView] addSubview:button];
    }

    [win center];
    [win makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];

    NSLog(@"RRTOOL: Window visible");

    [NSApp run];

    [pool drain];
    return 0;
}
