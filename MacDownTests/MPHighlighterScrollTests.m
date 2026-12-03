//
//  MPHighlighterScrollTests.m
//  MacDownTests
//
//  Text that scrolls into view must already be styled. Before, the highlighter waited at least
//  100 ms after a scroll before it styled the newly visible lines, so they first showed unstyled
//  (in the base font) and then jumped to the theme's style.
//

#import <XCTest/XCTest.h>
#import <AppKit/AppKit.h>
#import "HGMarkdownHighlighter.h"

@interface MPHighlighterScrollTests : XCTestCase
@end

@implementation MPHighlighterScrollTests

- (void)spin:(NSTimeInterval)seconds
{
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while ([until timeIntervalSinceNow] > 0)
        [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:until];
}

- (void)testLinesScrollingIntoViewAreStyledAtOnce
{
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 0, 400, 200)];
    scroll.hasVerticalScroller = YES;
    NSTextView *view = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, 400, 200)];
    view.minSize = NSMakeSize(0, 200);
    view.maxSize = NSMakeSize(FLT_MAX, FLT_MAX);
    view.verticallyResizable = YES;
    view.textContainer.widthTracksTextView = YES;
    scroll.documentView = view;

    NSMutableString *text = [NSMutableString string];
    for (int i = 0; i < 400; i++)
        [text appendFormat:@"# Heading %d\n\nSome text.\n\n", i];
    view.string = text;
    [view.layoutManager ensureLayoutForTextContainer:view.textContainer];

    HGMarkdownHighlighter *highlighter = [[HGMarkdownHighlighter alloc] initWithTextView:view waitInterval:0.0];
    [highlighter readClearTextStylesFromTextView];
    [highlighter applyStylesFromStylesheet:@"H1\nforeground: ff0000\n" withErrorHandler:^(NSArray *errors) {}];
    [highlighter activate];
    [highlighter parseAndHighlightNow];
    [self spin:1.0];

    NSColor *(^colorAt)(NSUInteger) = ^NSColor *(NSUInteger location) {
        return [view.textStorage attribute:NSForegroundColorAttributeName atIndex:location effectiveRange:NULL];
    };
    BOOL (^isRed)(NSColor *) = ^BOOL(NSColor *color) {
        NSColor *rgb = [color colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
        return rgb != nil && rgb.redComponent > 0.9 && rgb.greenComponent < 0.1 && rgb.blueComponent < 0.1;
    };
    NSUInteger first = [text rangeOfString:@"# Heading 0\n"].location;
    XCTAssertTrue(isRed(colorAt(first)), @"The first heading should be styled");

    // Scroll far down and look at once (no waiting), the heading now at the top of the view.
    NSPoint target = NSMakePoint(0, 5000);
    [scroll.contentView scrollToPoint:target];
    [scroll reflectScrolledClipView:scroll.contentView];
    [[NSNotificationCenter defaultCenter] postNotificationName:NSViewBoundsDidChangeNotification object:scroll.contentView];

    NSLayoutManager *manager = view.layoutManager;
    NSRange visible = [manager glyphRangeForBoundingRect:scroll.contentView.documentVisibleRect inTextContainer:view.textContainer];
    NSUInteger shown = [manager characterIndexForGlyphAtIndex:visible.location + 2];
    NSRange heading = [text rangeOfString:@"# Heading" options:0 range:NSMakeRange(shown, 300)];
    XCTAssertNotEqual(heading.location, (NSUInteger)NSNotFound);
    XCTAssertTrue(isRed(colorAt(heading.location)), @"Text that just scrolled into view should be styled without waiting");
    [highlighter deactivate];
}

@end
