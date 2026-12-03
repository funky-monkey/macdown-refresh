//
//  MPSwiftPortDocumentTests.m
//  MacDownTests
//
//  Smoke tests for the Swift ports of MPDocument and MPMainController. MPDocument is loaded
//  from its xib and driven by WebKit, so only the contract that Objective-C code, the xibs
//  and AppKit rely on is pinned here: selector names, outlets and a document opening,
//  rendering and closing in the test host.
//

#import <XCTest/XCTest.h>
#import <WebKit/WebKit.h>
#import "MacDown-Swift.h"
#import "MPPreferences.h"

@interface MPSwiftPortDocumentTests : XCTestCase
@end


@implementation MPSwiftPortDocumentTests

- (void)spinUntil:(BOOL (^)(void))condition timeout:(NSTimeInterval)timeout
{
    NSDate *end = [NSDate dateWithTimeIntervalSinceNow:timeout];
    while (!condition() && [end timeIntervalSinceNow] > 0)
        [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode
                                 beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
}

- (void)testObjectiveCSelectorsSurvivePort
{
    NSArray<NSString *> *selectors = @[
        // Actions used by the xibs, the menu and the toolbar.
        @"copyHtml:", @"exportHtml:", @"exportPdf:", @"exportHtmlAgain:", @"exportPdfAgain:",
        @"convertToH1:", @"convertToH2:", @"convertToH3:", @"convertToH4:", @"convertToH5:",
        @"convertToH6:", @"convertToParagraph:", @"toggleStrong:", @"toggleEmphasis:",
        @"toggleInlineCode:", @"toggleStrikethrough:", @"toggleUnderline:", @"toggleHighlight:",
        @"toggleComment:", @"toggleLink:", @"toggleImage:", @"toggleOrderedList:",
        @"toggleUnorderedList:", @"toggleBlockquote:", @"indent:", @"unindent:",
        @"insertNewParagraph:", @"setEditorOneQuarter:", @"setEditorThreeQuarters:",
        @"setEqualSplit:", @"toggleToolbar:", @"togglePreviewPane:", @"toggleEditorPane:",
        @"render:", @"zoomIn:", @"zoomOut:", @"printDocument:",
        // Properties (KVC / bindings / scripting).
        @"preferences", @"markdown", @"setMarkdown:", @"html", @"previewVisible", @"editorVisible",
        @"autosaveName", @"editor", @"preview", @"toolbarController",
        // Delegate methods that AppKit, WebKit and the renderer find by selector.
        @"splitViewDidResizeSubviews:", @"textView:doCommandBySelector:",
        @"textView:shouldChangeTextInRange:replacementString:",
        @"webView:resource:willSendRequest:redirectResponse:fromDataSource:",
        @"webView:didCommitLoadForFrame:", @"webView:didFinishLoadForFrame:",
        @"webView:didFailLoadWithError:forFrame:",
        @"webView:decidePolicyForNavigationAction:request:frame:decisionListener:",
        @"webView:doCommandBySelector:", @"webView:dragDestinationActionMaskForDraggingInfo:",
        @"rendererLoading", @"rendererMarkdown:", @"rendererHTMLTitle:", @"rendererExtensions:",
        @"rendererHasSmartyPants:", @"rendererRendersTOC:", @"rendererStyleName:",
        @"rendererDetectsFrontMatter:", @"rendererHasSyntaxHighlighting:", @"rendererHasMermaid:",
        @"rendererHasGraphviz:", @"rendererHasWavedrom:", @"rendererCodeBlockAccesory:",
        @"rendererHasMathJax:", @"rendererHighlightingThemeName:",
        @"renderer:didProduceHTMLOutput:", @"document:didPrint:context:",
        // Notification handlers.
        @"editorTextDidChange:", @"userDefaultsDidChange:", @"editorBoundsDidChange:",
        @"editorFrameDidChange:", @"didRequestEditorReload:", @"didRequestPreviewReload:",
        @"willStartLiveScroll:", @"didEndLiveScroll:", @"previewDidLiveScroll:",
    ];
    for (NSString *name in selectors) {
        XCTAssertTrue([MPDocument instancesRespondToSelector:NSSelectorFromString(name)],
                      @"MPDocument no longer responds to %@", name);
    }

    NSArray<NSString *> *controllerSelectors = @[
        @"showPreferencesWindow:", @"showHelp:", @"showContributing:", @"preferences",
        @"openUrlSchemeAppleEvent:withReplyEvent:", @"handoffNotificationReceived:",
        @"applicationDidFinishLaunching:", @"applicationDidBecomeActive:",
        @"applicationShouldOpenUntitledFile:",
    ];
    for (NSString *name in controllerSelectors) {
        XCTAssertTrue([MPMainController instancesRespondToSelector:NSSelectorFromString(name)],
                      @"MPMainController no longer responds to %@", name);
    }
}

- (void)testDocumentOpensRendersAndCloses
{
    NSError *error = nil;
    NSDocumentController *controller = [NSDocumentController sharedDocumentController];
    MPDocument *doc = (MPDocument *)[controller openUntitledDocumentAndDisplay:YES error:&error];
    XCTAssertNotNil(doc, @"%@", error);
    XCTAssertTrue([doc isKindOfClass:[MPDocument class]]);

    // Outlets from MPDocument.xib.
    XCTAssertNotNil([doc valueForKey:@"editor"]);
    XCTAssertNotNil([doc valueForKey:@"preview"]);
    XCTAssertNotNil([doc valueForKey:@"splitView"]);
    XCTAssertNotNil([doc valueForKey:@"toolbarController"]);
    XCTAssertNotNil([doc valueForKey:@"wordCountWidget"]);
    XCTAssertEqual(doc.preferences, [MPPreferences sharedInstance]);

    // The editor setup is queued on the main queue after the nib has loaded.
    [self spinUntil:^BOOL { return NO; } timeout:0.5];

    doc.markdown = @"# Hello: World/x\n\nSome *text*.";
    XCTAssertEqualObjects(doc.markdown, @"# Hello: World/x\n\nSome *text*.");
    XCTAssertEqualObjects([doc valueForKey:@"presumedFileName"], @"Hello- World-x");

    [doc render:nil];
    [self spinUntil:^BOOL { return [doc.html containsString:@"<h1"]; } timeout:5.0];
    XCTAssertTrue([doc.html containsString:@"<h1"], @"%@", doc.html);

    [doc close];
}

- (void)testPresumedFileNameOfEmptyUntitledDocument
{
    NSError *error = nil;
    NSDocumentController *controller = [NSDocumentController sharedDocumentController];
    MPDocument *doc = (MPDocument *)[controller openUntitledDocumentAndDisplay:YES error:&error];
    XCTAssertNotNil(doc, @"%@", error);
    doc.markdown = @"";
    XCTAssertEqualObjects([doc valueForKey:@"presumedFileName"],
                          NSLocalizedString(@"Untitled", @"default filename if no title can be determined"));
    [doc close];
}

@end
