#import <Cocoa/Cocoa.h>

@interface Controller : NSObject {
    int count;
    NSTextField *label;
}
- (void)setLabel:(NSTextField *)field;
- (void)clicked:(id)sender;
- (void)entered:(id)sender;
@end

@implementation Controller
- (void)setLabel:(NSTextField *)field {
    label = field;
}
- (void)clicked:(id)sender {
    count++;
    [label setStringValue:
        [NSString stringWithFormat:@"Clicks: %d",count]];
    NSLog(@"RRTEST: Button clicked %d",count);
}
- (void)entered:(id)sender {
    NSLog(@"RRTEST: Text entered: %@",[sender stringValue]);
}
- (void)windowDidMove:(NSNotification *)n {
    NSLog(@"RRTEST: Window moved");
}
- (void)windowDidResize:(NSNotification *)n {
    NSLog(@"RRTEST: Window resized");
}
- (void)windowDidBecomeKey:(NSNotification *)n {
    NSLog(@"RRTEST: Window became key");
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:
    (NSApplication *)app {
    return YES;
}
@end

int main(int argc, char **argv) {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    [NSApplication sharedApplication];

    Controller *c = [[Controller alloc] init];
    [NSApp setDelegate:c];

    NSMenu *bar = [[NSMenu alloc] init];
    NSMenuItem *item = [[NSMenuItem alloc] init];
    [bar addItem:item];
    [NSApp setMainMenu:bar];

    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"RRWindowTest"];
    [menu addItemWithTitle:@"Quit RRWindowTest"
                   action:@selector(terminate:)
            keyEquivalent:@"q"];
    [item setSubmenu:menu];

    NSWindow *window = [[NSWindow alloc]
        initWithContentRect:NSMakeRect(200,200,420,230)
        styleMask:NSTitledWindowMask |
                  NSClosableWindowMask |
                  NSMiniaturizableWindowMask |
                  NSResizableWindowMask
        backing:NSBackingStoreBuffered
        defer:NO];

    [window setTitle:@"ReverseRosetta Window Test"];
    [window setDelegate:c];
    [window setReleasedWhenClosed:NO];

    NSView *view = [window contentView];

    NSTextField *label = [[NSTextField alloc]
        initWithFrame:NSMakeRect(25,175,370,25)];
    [label setEditable:NO];
    [label setBordered:NO];
    [label setDrawsBackground:NO];
    [label setStringValue:@"Clicks: 0"];
    [view addSubview:label];
    [c setLabel:label];

    NSButton *button = [[NSButton alloc]
        initWithFrame:NSMakeRect(25,120,180,35)];
    [button setTitle:@"Click me"];
    [button setBezelStyle:NSRoundedBezelStyle];
    [button setTarget:c];
    [button setAction:@selector(clicked:)];
    [view addSubview:button];

    NSTextField *input = [[NSTextField alloc]
        initWithFrame:NSMakeRect(25,65,370,25)];
    [input setStringValue:@"Type here, then press Return"];
    [input setTarget:c];
    [input setAction:@selector(entered:)];
    [view addSubview:input];

    [window center];
    [window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];

    NSLog(@"RRTEST: Entering application event loop");
    [NSApp run];
    [pool drain];
    return 0;
}
