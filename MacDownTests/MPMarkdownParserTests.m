//
//  MPMarkdownParserTests.m
//  MacDownTests
//
//  Regression tests for Tools/patches/hoedown-gfm-fixes.patch: fenced code and
//  lists may interrupt a paragraph, and fenced code is never scanned for link
//  reference definitions. Upstream MacDown issues #1332, #1333 and #1344.
//

#import <XCTest/XCTest.h>
#import "document.h"
#import "html.h"
#import "buffer.h"

static NSString *MPRenderMarkdown(NSString *markdown)
{
    // Same extensions the app enables by default for fenced code, tables, etc.
    unsigned int extensions = HOEDOWN_EXT_AUTOLINK | HOEDOWN_EXT_FENCED_CODE
        | HOEDOWN_EXT_FOOTNOTES | HOEDOWN_EXT_NO_INTRA_EMPHASIS
        | HOEDOWN_EXT_TABLES | HOEDOWN_EXT_STRIKETHROUGH;
    hoedown_renderer *renderer = hoedown_html_renderer_new(0, 0);
    hoedown_document *document = hoedown_document_new(renderer, extensions, 16);
    hoedown_buffer *output = hoedown_buffer_new(1024);

    NSData *input = [markdown dataUsingEncoding:NSUTF8StringEncoding];
    hoedown_document_render(document, output, input.bytes, input.length);
    NSString *html = [[NSString alloc] initWithBytes:output->data
                                              length:output->size
                                            encoding:NSUTF8StringEncoding];
    hoedown_buffer_free(output);
    hoedown_document_free(document);
    hoedown_html_renderer_free(renderer);
    return html;
}


@interface MPMarkdownParserTests : XCTestCase
@end


@implementation MPMarkdownParserTests

- (void)testListMayFollowParagraphLineWithoutBlankLine
{
    NSString *html = MPRenderMarkdown(@"Ends with a colon:\n- one\n- two\n");
    XCTAssertTrue([html containsString:@"<p>Ends with a colon:</p>"], @"%@", html);
    XCTAssertTrue([html containsString:@"<li>one</li>"], @"%@", html);
    XCTAssertTrue([html containsString:@"<li>two</li>"], @"%@", html);
}

- (void)testFencedCodeMayFollowParagraphLineWithoutBlankLine
{
    NSString *html = MPRenderMarkdown(@"Some text\n```bat\n@echo off\n```\n");
    XCTAssertTrue([html containsString:@"<p>Some text</p>"], @"%@", html);
    XCTAssertTrue([html containsString:@"<pre><code class=\"language-bat\">"], @"%@", html);
    XCTAssertFalse([html containsString:@"<code>bat"], @"fence became inline code: %@", html);
}

- (void)testReferenceLookingLineInsideFencedCodeIsKept
{
    NSString *html = MPRenderMarkdown(
        @"```ts\ninterface MyObject {\n  [key: string]: string;\n}\n```\n");
    XCTAssertTrue([html containsString:@"[key: string]: string;"], @"%@", html);
}

- (void)testRealReferenceDefinitionOutsideCodeStillWorks
{
    NSString *html = MPRenderMarkdown(
        @"```\n[ref]: http://inside.example\n```\n\n[real]: http://example.com\nSee [real].\n");
    XCTAssertTrue([html containsString:@"[ref]: http://inside.example"], @"%@", html);
    XCTAssertTrue([html containsString:@"<a href=\"http://example.com\">real</a>"], @"%@", html);
}

- (void)testOnlyOrderedListsStartingAtOneInterruptParagraphs
{
    NSString *interrupts = MPRenderMarkdown(@"Intro\n1. first\n2. second\n");
    XCTAssertTrue([interrupts containsString:@"<ol>"], @"%@", interrupts);

    NSString *stays = MPRenderMarkdown(@"It happened in\n2014. It was a good year\n");
    XCTAssertFalse([stays containsString:@"<ol>"], @"%@", stays);
}

- (void)testSetextHeadersAndRulesAreUnaffected
{
    XCTAssertTrue([MPRenderMarkdown(@"Title\n---\n") containsString:@"<h2>Title</h2>"]);
    XCTAssertTrue([MPRenderMarkdown(@"before\n* * *\nafter\n") containsString:@"<hr>"]);
}

@end
