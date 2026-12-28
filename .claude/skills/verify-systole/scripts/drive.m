// Loaded into the test copy of Systole only, never into the app or its build. It reads commands from stdin and does with the app's own
// controls what a hand would do: a press is `performClick:` on the button, a song is a double click on its row. It also keeps the copy
// off the network, silent, nearly invisible, and out of the way of the keyboard and the media keys.
#import <AppKit/AppKit.h>
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <dlfcn.h>
#import <objc/runtime.h>

static NSInteger clickedRow = -1;
static void say(NSString *text) { fprintf(stdout, "%s\n", text.UTF8String); fflush(stdout); }
static NSString *trim(NSString *s) { return [s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; }
#define SWAP(C, S, BLOCK) method_setImplementation(class_getInstanceMethod(C, S), imp_implementationWithBlock(BLOCK))

static NSArray<NSView *> *roots(void) {
    NSMutableArray *all = NSMutableArray.new;
    // The mini player's popover comes first while it is open, so its controls win from those of the window behind it.
    for (NSWindow *w in NSApp.windows) if (w.isVisible && ![w.className containsString:@"StatusBar"]) [all insertObject:w.contentView atIndex:[w.className containsString:@"Popover"] ? 0 : all.count];
    return all;
}
static void walk(NSView *v, void (^see)(NSView *)) {
    if (!v) return;
    // What is scrolled away or in a page that isn't shown can't be seen or pressed.
    if (v.isHidden || NSIsEmptyRect(v.visibleRect)) return;
    see(v);
    for (NSView *sub in v.subviews) walk(sub, see);
}
static NSString *nameOf(NSView *v) {
    if (![v isKindOfClass:NSControl.class]) return nil;
    // A button with only a picture keeps AppKit's title, "Button", and has its name for VoiceOver.
    if ([v isKindOfClass:NSButton.class] && trim([(NSButton *)v title]).length && ![[(NSButton *)v title] isEqual:@"Button"]) return trim([(NSButton *)v title]);
    if ([v isKindOfClass:NSTextField.class]) return [(NSTextField *)v isEditable] ? [(NSTextField *)v placeholderString] : nil;
    return v.accessibilityLabel.length ? v.accessibilityLabel : nil;
}
// "Shuffle #2" is the second one on screen, from the top of the window down as the views are nested.
static id find(NSString *name, Class kind) {
    NSRange mark = [name rangeOfString:@" #" options:NSBackwardsSearch];
    __block NSInteger left = mark.length ? [name substringFromIndex:mark.location + 2].integerValue : 1;
    if (mark.length) name = [name substringToIndex:mark.location];
    __block id found = nil;
    walk(roots().firstObject, ^(NSView *v) { if (!found && [v isKindOfClass:kind] && [nameOf(v) isEqual:name] && --left == 0) found = v; });
    return found;
}
static NSTableView *songs(void) {
    // The largest list on screen. The sidebar's playlists and "Up next" are narrower.
    __block NSTableView *best = nil;
    walk(roots().firstObject, ^(NSView *v) { if ([v isKindOfClass:NSTableView.class] && v.frame.size.width > best.frame.size.width) best = (id)v; });
    return best;
}
static NSString *words(NSView *root) {
    NSMutableArray *out = NSMutableArray.new;
    walk(root, ^(NSView *v) { if ([v isKindOfClass:NSTextField.class] && trim([(NSTextField *)v stringValue]).length) [out addObject:trim([(NSTextField *)v stringValue])]; });
    return [out componentsJoinedByString:@" | "];
}
static NSMenuItem *menuItem(NSMenu *menu, NSString *title) {
    for (NSMenuItem *i in menu.itemArray) { if ([i.title isEqual:title]) return i; NSMenuItem *in = i.submenu ? menuItem(i.submenu, title) : nil; if (in) return in; }
    return nil;
}
// A key as the keyboard sends it, through the app's own queue: "S", "⌘K", "⇧⌘Z", "Return", "Escape", "↓". The copy is never in front, so
// its window is said to have the keyboard meanwhile. Without that AppKit asks the menu bar and nobody else.
static BOOL keyboard = NO;
// AppKit turns all lines of the menu bar off for an app that is never in front, so whether one works is asked here as AppKit would.
static BOOL works(NSMenuItem *i) {
    if (!i.action) return NO;
    id to = i.target ?: [NSApp targetForAction:i.action to:nil from:i];
    if (!to && [NSApp.keyWindow.firstResponder respondsToSelector:i.action]) to = NSApp.keyWindow.firstResponder;
    if (![to respondsToSelector:i.action]) return NO;
    return ![to respondsToSelector:@selector(validateMenuItem:)] || [to validateMenuItem:i];
}
static BOOL menuTakes(NSMenu *menu, NSEvent *e) {
    NSUInteger all = NSEventModifierFlagControl | NSEventModifierFlagOption | NSEventModifierFlagShift | NSEventModifierFlagCommand;
    for (NSMenuItem *i in menu.itemArray) {
        if (i.submenu && menuTakes(i.submenu, e)) return YES;
        if (!i.keyEquivalent.length || ![i.keyEquivalent isEqual:e.charactersIgnoringModifiers.lowercaseString] || (i.keyEquivalentModifierMask & all) != (e.modifierFlags & all)) continue;
        if (works(i)) [NSApp sendAction:i.action to:i.target from:i];
        return YES;
    }
    return NO;
}
static void pressKey(NSString *word) {
    NSDictionary *odd = @{@"↑": @"\uF700", @"↓": @"\uF701", @"←": @"\uF702", @"→": @"\uF703", @"Space": @" ", @"Return": @"\r", @"Escape": @"\x1b", @"Backspace": @"\x7f"};
    NSDictionary *codes = @{@"↑": @126, @"↓": @125, @"←": @123, @"→": @124, @"Space": @49, @"Return": @36, @"Escape": @53, @"Backspace": @51};
    NSUInteger held = 0;
    NSArray *signs = @[@"⌃", @"⌥", @"⇧", @"⌘"];
    NSUInteger flags[] = {NSEventModifierFlagControl, NSEventModifierFlagOption, NSEventModifierFlagShift, NSEventModifierFlagCommand};
    for (NSUInteger i = 0; i < 4; i++) if ([word hasPrefix:signs[i]] && word.length > 1) { held |= flags[i]; word = [word substringFromIndex:1]; }
    NSString *text = odd[word] ?: (held & NSEventModifierFlagShift) ? word : word.lowercaseString;
    if ([@"↑↓←→" containsString:word]) held |= NSEventModifierFlagFunction | NSEventModifierFlagNumericPad;
    NSWindow *w = nil;
    for (NSWindow *one in NSApp.windows) if (one.contentView == roots().firstObject) w = one;
    keyboard = YES;
    // Codes of letters depend on the keyboard, and the app doesn't read them.
    [NSApp postEvent:[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:held timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:w.windowNumber context:nil characters:text charactersIgnoringModifiers:text isARepeat:NO keyCode:[codes[word] ?: @0 unsignedShortValue]] atStart:NO];
    NSEvent *next;
    while ((next = [NSApp nextEventMatchingMask:NSEventMaskKeyDown untilDate:NSDate.distantPast inMode:NSDefaultRunLoopMode dequeue:YES])) [NSApp sendEvent:next];
    keyboard = NO;
}
// A press of a button at the side of a mouse: 3 is back, 4 is forward.
static void pressSide(int64_t which) {
    NSWindow *w = roots().firstObject.window;
    CGEventRef raw = CGEventCreateCopy([NSEvent mouseEventWithType:NSEventTypeOtherMouseDown location:NSMakePoint(300, 300) modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:w.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1].CGEvent);
    CGEventSetIntegerValueField(raw, kCGMouseEventButtonNumber, which);
    [NSApp postEvent:[NSEvent eventWithCGEvent:raw] atStart:NO];
    CFRelease(raw);
    NSEvent *next;
    while ((next = [NSApp nextEventMatchingMask:NSEventMaskOtherMouseDown untilDate:NSDate.distantPast inMode:NSDefaultRunLoopMode dequeue:YES])) [NSApp sendEvent:next];
}
static void shoot(NSString *path) {
    // The main window, or the popover while it is open, drawn by the app itself. No screen recording and no permission.
    NSView *v = roots().firstObject;
    if (!v) { say(@"FAILED shot: no window"); return; }
    // What the graphics chip draws isn't in such a picture, so the app is asked for a still one of the visualizer.
    __block NSView *moving = nil;
    walk(v, ^(NSView *sub) { if ([sub.className isEqual:@"MTKView"]) moving = sub; });
    if (moving) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wundeclared-selector"
        [(NSObject *)NSApp.delegate performSelector:@selector(still:) withObject:@"still"];
#pragma clang diagnostic pop
    }
    NSBitmapImageRep *rep = [v bitmapImageRepForCachingDisplayInRect:v.bounds];
    [v cacheDisplayInRect:v.bounds toBitmapImageRep:rep];
    BOOL ok = [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:path atomically:YES];
    if (moving) { moving.hidden = NO; [moving.superview.subviews enumerateObjectsUsingBlock:^(NSView *sub, NSUInteger i, BOOL *stop) { if (i == 1) sub.hidden = YES; }]; }
    say([NSString stringWithFormat:@"%@ shot %@", ok ? @"ok" : @"FAILED", path]);
}
static void run(NSString *line) {
    NSRange gap = [line rangeOfString:@" "];
    NSString *verb = gap.length ? [line substringToIndex:gap.location] : line, *rest = gap.length ? [line substringFromIndex:gap.location + 1] : @"";
    if ([verb isEqual:@"press"]) {
        NSButton *b = find(rest, NSButton.class);
        if (!b) { say([@"FAILED press: no button named " stringByAppendingString:rest]); return; }
        if (!b.isEnabled) { say([@"FAILED press: disabled " stringByAppendingString:rest]); return; }
        say([@"ok press " stringByAppendingString:rest]);
        [b performClick:nil];
    } else if ([verb isEqual:@"menu"]) {
        NSMenuItem *i = menuItem(NSApp.mainMenu, rest);
        if (!i) { say([@"FAILED menu: no item named " stringByAppendingString:rest]); return; }
        say([@"ok menu " stringByAppendingString:rest]);
        [i.menu performActionForItemAtIndex:[i.menu indexOfItem:i]];
    } else if ([verb isEqual:@"type"]) {
        NSTextField *f = find(@"Search songs, artists and podcasts", NSTextField.class);
        f.stringValue = rest;
        [f sendAction:f.action to:f.target];
        say(f ? [@"ok type " stringByAppendingString:rest] : @"FAILED type: no search field");
    } else if ([verb isEqual:@"play"]) {
        // The song whose row has these words, as a double click on it.
        NSTableView *t = songs();
        for (NSInteger i = 0; i < t.numberOfRows; i++) if ([words([t viewAtColumn:0 row:i makeIfNecessary:YES]) containsString:rest]) {
            clickedRow = i;
            say([NSString stringWithFormat:@"ok play row %ld", (long)i]);
            [t sendAction:t.doubleAction ?: t.action to:t.target];
            clickedRow = -1;
            return;
        }
        say([@"FAILED play: no row with " stringByAppendingString:rest]);
    } else if ([verb isEqual:@"key"]) {
        pressKey(rest);
        say([@"ok key " stringByAppendingString:rest]);
    } else if ([verb isEqual:@"keys"]) {
        // Letter by letter, to whatever has the focus.
        [rest enumerateSubstringsInRange:NSMakeRange(0, rest.length) options:NSStringEnumerationByComposedCharacterSequences usingBlock:^(NSString *c, NSRange a, NSRange b, BOOL *stop) { pressKey([c isEqual:@" "] ? @"Space" : c); }];
        say([@"ok keys " stringByAppendingString:rest]);
    } else if ([verb isEqual:@"focus"]) {
        // What has the keyboard, by the name VoiceOver has for it, and what is typed in it.
        id first = [roots().firstObject window].firstResponder;
        NSView *v = [first isKindOfClass:NSText.class] ? (id)[(NSText *)first delegate] : first;
        BOOL named = [v isKindOfClass:NSView.class];
        say([NSString stringWithFormat:@"focus %@ \"%@\" has \"%@\"", v.className, named ? v.accessibilityLabel ?: @"" : @"", [v isKindOfClass:NSTextField.class] ? [(NSTextField *)v stringValue] : @""]);
    } else if ([verb isEqual:@"side"]) {
        pressSide(rest.integerValue);
        say([@"ok side " stringByAppendingString:rest]);
    } else if ([verb isEqual:@"rows"]) {
        NSTableView *t = songs();
        NSInteger most = rest.length ? rest.integerValue : 60;
        say([NSString stringWithFormat:@"rows %ld", (long)t.numberOfRows]);
        for (NSInteger i = 0; i < MIN(t.numberOfRows, most); i++) say([NSString stringWithFormat:@"  %ld. %@", (long)i, words([t viewAtColumn:0 row:i makeIfNecessary:YES])]);
    } else if ([verb isEqual:@"text"]) {
        // Only what is in front: the mini player while it is open, or else the window.
        say([@"text " stringByAppendingString:words(roots().firstObject)]);
    } else if ([verb isEqual:@"controls"]) {
        walk(roots().firstObject, ^(NSView *v) { if (nameOf(v)) say([NSString stringWithFormat:@"  %@ \"%@\"", v.className, nameOf(v)]); });
    } else if ([verb isEqual:@"slide"]) {
        // "slide 125 hertz 6" moves a slider to a value.
        NSRange last = [rest rangeOfString:@" " options:NSBackwardsSearch];
        NSSlider *s = last.length ? find([rest substringToIndex:last.location], NSSlider.class) : nil;
        s.doubleValue = last.length ? [rest substringFromIndex:last.location].doubleValue : 0;
        if (s) [s sendAction:s.action to:s.target];
        say([s ? @"ok slide " : @"FAILED slide: no slider for " stringByAppendingString:rest]);
    } else if ([verb isEqual:@"key"]) {
        // "key 53" is a key going down, by its number, as the window gets it.
        NSWindow *w = roots().firstObject.window;
        [NSApp sendEvent:[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:w.windowNumber context:nil characters:@"" charactersIgnoringModifiers:@"" isARepeat:NO keyCode:rest.intValue]];
        say([@"ok key " stringByAppendingString:rest]);
    } else if ([verb isEqual:@"scroll"]) {
        // "scroll -300" turns the wheel this many points over the middle of the window, -300 being further down, on what is in front there.
        NSView *v = roots().firstObject, *under = [v hitTest:[v.superview convertPoint:NSMakePoint(NSMidX(v.bounds), NSMidY(v.bounds)) fromView:v]];
        NSScrollView *s = under.enclosingScrollView;
        CGEventRef turn = CGEventCreateScrollWheelEvent(NULL, kCGScrollEventUnitPixel, 1, rest.intValue);
        CGFloat before = s.contentView.bounds.origin.y;
        [s scrollWheel:[NSEvent eventWithCGEvent:turn]];
        CFRelease(turn);
        say([NSString stringWithFormat:@"%@ scroll %@: from %.0f to %.0f", s ? @"ok" : @"FAILED", rest, before, s.contentView.bounds.origin.y]);
    } else if ([verb isEqual:@"hears"] || [verb isEqual:@"speaks"]) {
        // "hears 1000 -40 -20": how strong a tone is in what the app hears, in dB, between these. No speaker plays it here.
        // "speaks" is the same for what leaves through our own speaker, when Spotify's sound goes through the equalizer.
        uint32_t (*heard)(float *, size_t) = dlsym(RTLD_DEFAULT, [verb isEqual:@"hears"] ? "systole_ear_heard" : "systole_ear_spoken");
        float all[2048];
        uint32_t rate = heard ? heard(all, 2048) : 0;
        double c = 0, s = 0, hz = rest.doubleValue;
        NSArray *ends = [rest componentsSeparatedByString:@" "];
        for (int i = 0; rate && i < 2048; i++) { double a = 2 * M_PI * hz * i / rate, w = 0.5 - 0.5 * cos(2 * M_PI * i / 2048); c += all[i] * w * cos(a); s += all[i] * w * sin(a); }
        double db = rate ? 20 * log10(hypot(c, s) * 4 / 2048 + 1e-9) : -180;
        BOOL good = heard && ends.count == 3 && db >= [ends[1] doubleValue] && db <= [ends[2] doubleValue];
        say([NSString stringWithFormat:@"%@ %@ %@: %.1f dB", good ? @"ok" : @"FAILED", verb, rest, db]);
    } else if ([verb isEqual:@"ear"]) {
        // "ear 3": how far it is with Spotify's player. 0 off, 1 nothing heard yet, 2 it hears, 3 it plays through the equalizer.
        int32_t (*state)(void) = dlsym(RTLD_DEFAULT, "systole_ear_state");
        int is = state ? state() : -1;
        say([NSString stringWithFormat:@"%@ ear %@: it is %d", state && is == rest.intValue ? @"ok" : @"FAILED", rest, is]);
    } else if ([verb isEqual:@"shot"]) shoot(rest);
    else if ([verb isEqual:@"quit"]) [NSApp terminate:nil];
    else say([@"FAILED unknown command " stringByAppendingString:line]);
}

static void listen_for_commands(void) {
    static dispatch_source_t in;
    static NSMutableData *left;
    left = NSMutableData.new;
    in = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_event_handler(in, ^{
        char bytes[4096];
        ssize_t got = read(0, bytes, sizeof bytes);
        if (got <= 0) { dispatch_source_cancel(in); [NSApp terminate:nil]; return; }
        [left appendBytes:bytes length:got];
        NSRange end;
        while ((end = [left rangeOfData:[NSData dataWithBytes:"\n" length:1] options:0 range:NSMakeRange(0, left.length)]).length) {
            NSString *line = [[NSString alloc] initWithData:[left subdataWithRange:NSMakeRange(0, end.location)] encoding:NSUTF8StringEncoding];
            [left replaceBytesInRange:NSMakeRange(0, end.location + 1) withBytes:NULL length:0];
            run(line);
            say(@"done");
        }
    });
    dispatch_resume(in);
    say([NSString stringWithFormat:@"ready %@", NSBundle.mainBundle.bundleIdentifier]);
    say(@"done");
}

__attribute__((constructor)) static void start(void) {
    if (!getenv("SYSTOLE_VERIFY")) return;
    // Soloist and the tools the app starts must not load this too.
    unsetenv("DYLD_INSERT_LIBRARIES");
    SWAP(NSApplication.class, @selector(activateIgnoringOtherApps:), ^(id s, BOOL b) {});
    Method policy = class_getInstanceMethod(NSApplication.class, @selector(setActivationPolicy:));
    BOOL (*setPolicy)(id, SEL, NSInteger) = (void *)method_getImplementation(policy);
    method_setImplementation(policy, imp_implementationWithBlock(^BOOL(id s, NSInteger p) { return setPolicy(s, @selector(setActivationPolicy:), 1); }));
    SWAP(NSWindow.class, @selector(makeKeyAndOrderFront:), ^(NSWindow *w, id x) { w.alphaValue = 0.02; w.ignoresMouseEvents = YES; [w orderFrontRegardless]; });
    // The mini player closes on a click outside it. Here such a click is of whoever uses this Mac meanwhile, so it stays open until told.
    Method closes = class_getInstanceMethod(NSPopover.class, @selector(setBehavior:));
    void (*setCloses)(id, SEL, NSInteger) = (void *)method_getImplementation(closes);
    method_setImplementation(closes, imp_implementationWithBlock(^(id s, NSInteger b) { setCloses(s, @selector(setBehavior:), NSPopoverBehaviorApplicationDefined); }));
    SWAP(MPNowPlayingInfoCenter.class, @selector(setNowPlayingInfo:), ^(id s, id x) {});
    SWAP(MPNowPlayingInfoCenter.class, @selector(setPlaybackState:), ^(id s, NSUInteger x) {});
    SWAP(MPRemoteCommand.class, @selector(addTarget:action:), ^(id s, id t, SEL a) {});
    SWAP(AVPlayer.class, @selector(setVolume:), ^(id s, float v) {});
    Method playing = class_getInstanceMethod(AVPlayer.class, @selector(play));
    void (*play)(id, SEL) = (void *)method_getImplementation(playing);
    method_setImplementation(playing, imp_implementationWithBlock(^(AVPlayer *p) { p.muted = YES; play(p, @selector(play)); }));
    Method clicked = class_getInstanceMethod(NSTableView.class, @selector(clickedRow));
    NSInteger (*row)(id, SEL) = (void *)method_getImplementation(clicked);
    method_setImplementation(clicked, imp_implementationWithBlock(^NSInteger(id s) { return clickedRow >= 0 ? clickedRow : row(s, @selector(clickedRow)); }));
    Method front = class_getInstanceMethod(NSApplication.class, @selector(keyWindow));
    id (*keyWindow)(id, SEL) = (void *)method_getImplementation(front);
    method_setImplementation(front, imp_implementationWithBlock(^id(id s) { return keyboard ? [roots().firstObject window] : keyWindow(s, @selector(keyWindow)); }));
    SWAP(NSMenu.class, @selector(performKeyEquivalent:), ^BOOL(NSMenu *menu, NSEvent *e) { return menu == NSApp.mainMenu && menuTakes(menu, e); });
    Method active = class_getInstanceMethod(NSApplication.class, @selector(isActive));
    BOOL (*isActive)(id, SEL) = (void *)method_getImplementation(active);
    method_setImplementation(active, imp_implementationWithBlock(^BOOL(id s) { return keyboard || isActive(s, @selector(isActive)); }));
    // Requests go to a port of this Mac where nobody answers. Soloist's socket is another kind of task and isn't touched.
    Class net = [[NSURLSession sessionWithConfiguration:NSURLSessionConfiguration.ephemeralSessionConfiguration] class];
    Method ask = class_getInstanceMethod(net, @selector(dataTaskWithRequest:));
    id (*asks)(id, SEL, id) = (void *)method_getImplementation(ask);
    method_setImplementation(ask, imp_implementationWithBlock(^id(id s, NSURLRequest *r) {
        NSMutableURLRequest *c = r.mutableCopy;
        // Except for lyrics, which verify.py answers itself, with songs of its own.
        NSString *lyrics = [r.URL.host isEqual:@"lrclib.net"] ? NSProcessInfo.processInfo.environment[@"SYSTOLE_LYRICS"] : nil;
        c.URL = [NSURL URLWithString:lyrics ? [NSString stringWithFormat:@"http://127.0.0.1:%@/?%@", lyrics, r.URL.query] : @"http://127.0.0.1:9/"];
        return asks(s, @selector(dataTaskWithRequest:), c);
    }));
    // While the app starts, it waits for a tool it runs, and the main queue goes on meanwhile. A press then would be undone by the first page,
    // which a click can't meet: it waits its turn. So commands are read once the app's own start is over.
    Method delegate = class_getInstanceMethod(NSApplication.class, @selector(setDelegate:));
    void (*setDelegate)(id, SEL, id) = (void *)method_getImplementation(delegate);
    method_setImplementation(delegate, imp_implementationWithBlock(^(id s, id d) {
        Method began = class_getInstanceMethod([d class], @selector(applicationDidFinishLaunching:));
        void (*begin)(id, SEL, id) = (void *)method_getImplementation(began);
        method_setImplementation(began, imp_implementationWithBlock(^(id me, id note) { begin(me, @selector(applicationDidFinishLaunching:), note); listen_for_commands(); }));
        setDelegate(s, @selector(setDelegate:), d);
    }));
}
