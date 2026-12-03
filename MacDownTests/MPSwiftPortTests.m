//
//  MPSwiftPortTests.m
//  MacDownTests
//
//  Behaviour of the Swift ports of small Objective-C categories. The expected
//  values were produced by running the original Objective-C implementations
//  (see git history) on the same inputs, so these pin the old behaviour.
//

#import <XCTest/XCTest.h>
#import <M13OrderedDictionary/M13OrderedDictionary.h>
#import "MacDown-Swift.h"

@interface MPSwiftPortTests : XCTestCase
@end


@implementation MPSwiftPortTests

#pragma mark - NSColor+HTML

- (void)testHTMLColorNames
{
    // "r,g,b,a" (6 decimals) as produced by the original implementation, or "nil".
    NSDictionary<NSString *, NSString *> *cases = @{
        @"#123456": @"0.070588,0.203922,0.337255,1.000000",
        @"#123": @"0.066667,0.133333,0.200000,1.000000",
        @"#abc": @"0.666667,0.733333,0.800000,1.000000",
        @"#ABC": @"0.666667,0.733333,0.800000,1.000000",
        @"#fff": @"1.000000,1.000000,1.000000,1.000000",
        @"#000000": @"0.000000,0.000000,0.000000,1.000000",
        @"#FFFFFF": @"1.000000,1.000000,1.000000,1.000000",
        @"#12345": @"nil",
        @"#1234": @"nil",
        @"#": @"nil",
        @"#GGGGGG": @"0.000000,0.000000,0.000000,1.000000",
        @"#12G456": @"0.000000,0.000000,0.070588,1.000000",
        @"#ggg": @"0.000000,0.000000,0.000000,1.000000",
        @"#0x1234": @"0.000000,0.070588,0.203922,1.000000",
        @"red": @"1.000000,0.000000,0.000000,1.000000",
        @"RED": @"1.000000,0.000000,0.000000,1.000000",
        @"Red": @"1.000000,0.000000,0.000000,1.000000",
        @"aliceblue": @"0.941176,0.972549,1.000000,1.000000",
        @"mediumpurple": @"0.576471,0.439216,0.847059,1.000000",
        @"grey": @"0.501961,0.501961,0.501961,1.000000",
        @"darkslategrey": @"0.184314,0.309804,0.309804,1.000000",
        @"yellowgreen": @"0.603922,0.803922,0.196078,1.000000",
        @"unknown": @"nil",
        @"": @"nil",
        @"transparent": @"nil",
        @"rgb(1,2,3)": @"0.003922,0.007843,0.011765,1.000000",
        @"rgb( 10 , 20 , 30 )": @"0.039216,0.078431,0.117647,1.000000",
        @"rgb(255,255,255)": @"1.000000,1.000000,1.000000,1.000000",
        @"rgb(1,2)": @"nil",
        @"rgb(1,2,3,4)": @"nil",
        @"RGB(1,2,3)": @"nil",
        @"rgb(a,b,c)": @"0.000000,0.000000,0.000000,1.000000",
        @"rgb(300,-5,12.5)": @"1.176471,-0.019608,0.049020,1.000000",
        @"rgba(255, 0, 0, 0.5)": @"1.000000,0.000000,0.000000,0.500000",
        @"rgba(1,2,3,1)": @"0.003922,0.007843,0.011765,1.000000",
        @"rgba(1,2,3)": @"nil",
        @"rgba(0,0,0,0)": @"0.000000,0.000000,0.000000,0.000000",
        @"rgba(10,20,30,2)": @"0.039216,0.078431,0.117647,0.996078",
    };
    for (NSString *input in cases)
    {
        NSColor *color = [NSColor colorWithHTMLName:input];
        NSString *actual = @"nil";
        if (color)
        {
            CGFloat r, g, b, a;
            [color getRed:&r green:&g blue:&b alpha:&a];
            actual = [NSString stringWithFormat:@"%.6f,%.6f,%.6f,%.6f", r, g, b, a];
        }
        XCTAssertEqualObjects(actual, cases[input], @"%@", input);
    }
    XCTAssertNil([NSColor colorWithHTMLName:nil]);
}

#pragma mark - NSObject+HTMLTabularize

- (void)testHTMLTable
{
    M13MutableOrderedDictionary *ordered = [M13MutableOrderedDictionary orderedDictionary];
    [ordered addObject:@"one" pairedWithKey:@"a"];
    [ordered addObject:@"<two>" pairedWithKey:@"b"];
    [ordered addObject:@[@3] pairedWithKey:@"c"];

    NSDictionary<NSString *, NSObject *> *inputs = @{
        @"null": [NSNull null],
        @"escape": @"<b>&\"x\"'</b>",
        @"number": @-7,
        @"emptyarray": @[],
        @"emptydict": @{},
        @"array-escape": @[@"<i>", @"a&b"],
        @"nested-array": @[@[@1, @2], @[@"x"]],
        @"dict-single": @{@"k": @"v"},
        @"dict-null": @{@"k": [NSNull null]},
        @"dict-nested": @{@"outer": @{@"inner": @"v"}},
        @"ordered": ordered,
        @"date-ish": [NSURL URLWithString:@"http://x.com/a?b=1&c=2"],
    };
    // Expected output of the original Objective-C implementation.
    NSDictionary<NSString *, NSString *> *expected = @{
        @"null": @"",
        @"escape": @"&lt;b&gt;&amp;&quot;x&quot;&apos;&lt;/b&gt;",
        @"number": @"-7",
        @"emptyarray": @"<table><tbody><tr></tr></tbody></table>",
        @"emptydict": @"<table><thead><tr></tr></thead><tbody><tr></tr></tbody></table>",
        @"array-escape": @"<table><tbody><tr><td>&lt;i&gt;</td><td>a&amp;b</td></tr></tbody></table>",
        @"nested-array": @"<table><tbody><tr><td><table><tbody><tr><td>1</td><td>2</td></tr></tbody></table></td><td><table><tbody><tr><td>x</td></tr></tbody></table></td></tr></tbody></table>",
        @"dict-single": @"<table><thead><tr><th>k</th></tr></thead><tbody><tr><td>v</td></tr></tbody></table>",
        @"dict-null": @"<table><thead><tr><th>k</th></tr></thead><tbody><tr><td></td></tr></tbody></table>",
        @"dict-nested": @"<table><thead><tr><th>outer</th></tr></thead><tbody><tr><td><table><thead><tr><th>inner</th></tr></thead><tbody><tr><td>v</td></tr></tbody></table></td></tr></tbody></table>",
        @"ordered": @"<table><thead><tr><th>a</th><th>b</th><th>c</th></tr></thead><tbody><tr><td>one</td><td>&lt;two&gt;</td><td><table><tbody><tr><td>3</td></tr></tbody></table></td></tr></tbody></table>",
        @"date-ish": @"http://x.com/a?b=1&amp;c=2",
    };
    XCTAssertEqual(inputs.count, expected.count);
    for (NSString *name in inputs)
        XCTAssertEqualObjects([inputs[name] HTMLTable], expected[name], @"%@", name);

    NSArray *keys = [[NSObject class] performSelector:NSSelectorFromString(@"validKeysForHandlebars")];
    XCTAssertEqualObjects(keys, @[@"HTMLTable"]);
}

#pragma mark - NSString+LineOffsets

- (void)testLineOffsets
{
    NSDictionary<NSString *, NSArray<NSNumber *> *> *cases = @{
        @"": @[@0],
        @"a": @[@0, @2],
        @"a\n": @[@0, @2],
        @"abc\ndef": @[@0, @4, @8],
        @"a\r\nb": @[@0, @2, @4],
        @"\n\n": @[@0, @1, @2],
        @"héllo\nwörld": @[@0, @6, @12],
        @"\U0001F600\nx": @[@0, @3, @5],   // emoji counts as two UTF-16 units
        @"one\ntwo\nthree\n": @[@0, @4, @8, @14],
    };
    [cases enumerateKeysAndObjectsUsingBlock:^(NSString *s, NSArray *expected, BOOL *stop) {
        XCTAssertEqualObjects(s.lineOffsets, expected, @"%@", s);
    }];
}

- (void)testOffsetOfLineAtLineNumber
{
    // Line numbers 0...5 for each string. Line 0 wraps around in the original
    // implementation and yields the offset past the last line.
    NSDictionary<NSString *, NSArray<NSNumber *> *> *cases = @{
        @"": @[@0, @0, @0, @0, @0, @0],
        @"a": @[@2, @0, @2, @2, @2, @2],
        @"abc\ndef": @[@8, @0, @4, @8, @8, @8],
        @"a\r\nb": @[@4, @0, @2, @4, @4, @4],
        @"\n\n": @[@2, @0, @1, @2, @2, @2],
        @"\U0001F600\nx": @[@5, @0, @3, @5, @5, @5],
        @"one\ntwo\nthree\n": @[@14, @0, @4, @8, @14, @14],
    };
    [cases enumerateKeysAndObjectsUsingBlock:^(NSString *s, NSArray *expected, BOOL *stop) {
        for (NSUInteger n = 0; n < expected.count; n++)
        {
            XCTAssertEqual([s getOffsetOfLineAtLineNumber:n],
                           [expected[n] unsignedIntegerValue],
                           @"line %lu of %@", (unsigned long)n, s);
        }
    }];
}

#pragma mark - NSPasteboard+Types

- (void)testURLForType
{
    NSPasteboard *pasteboard = [NSPasteboard pasteboardWithUniqueName];
    NSDictionary<NSString *, NSString *> *cases = @{   // input -> absoluteString, or NSNull
        @"http://a.com/x": @"http://a.com/x",
        @"HTTPS://b.org": @"HTTPS://b.org",
        @"file:///tmp/x": @"file:///tmp/x",
        @"HtTp://MiXed.example": @"HtTp://MiXed.example",
    };
    for (NSString *input in cases)
    {
        [pasteboard clearContents];
        [pasteboard setString:input forType:NSPasteboardTypeString];
        XCTAssertEqualObjects([pasteboard URLForType:NSPasteboardTypeString].absoluteString,
                              cases[input], @"%@", input);
    }
    for (NSString *rejected in @[@"ftp://x.com", @"not a url", @"", @"mailto:a@b.c"])
    {
        [pasteboard clearContents];
        [pasteboard setString:rejected forType:NSPasteboardTypeString];
        XCTAssertNil([pasteboard URLForType:NSPasteboardTypeString], @"%@", rejected);
    }
    [pasteboard clearContents];
    XCTAssertNil([pasteboard URLForType:NSPasteboardTypeString], @"empty pasteboard");
}

#pragma mark - NSJSONSerialization+File

- (void)testJSONObjectWithFile
{
    NSString *dir = NSTemporaryDirectory();
    NSString *good = [dir stringByAppendingPathComponent:@"swiftport-good.json"];
    NSString *bad = [dir stringByAppendingPathComponent:@"swiftport-bad.json"];
    [@"{\"a\": [1, 2, {\"b\": null}], \"c\": \"d\"}" writeToFile:good atomically:YES
                                                       encoding:NSUTF8StringEncoding error:NULL];
    [@"{ not json" writeToFile:bad atomically:YES encoding:NSUTF8StringEncoding error:NULL];

    NSError *error = nil;
    id object = [NSJSONSerialization JSONObjectWithFileAtURL:[NSURL fileURLWithPath:good]
                                                     options:0 error:&error];
    XCTAssertNil(error);
    NSDictionary *expected = @{@"a": @[@1, @2, @{@"b": [NSNull null]}], @"c": @"d"};
    XCTAssertEqualObjects(object, expected);

    error = nil;
    XCTAssertNil([NSJSONSerialization JSONObjectWithFileAtURL:[NSURL fileURLWithPath:bad]
                                                      options:0 error:&error]);
    XCTAssertNotNil(error, @"invalid JSON reports an error");

    error = nil;
    NSURL *missing = [NSURL fileURLWithPath:[dir stringByAppendingPathComponent:@"swiftport-missing.json"]];
    XCTAssertNil([NSJSONSerialization JSONObjectWithFileAtURL:missing options:0 error:&error]);
    XCTAssertNotNil(error, @"missing file reports an error");

    [[NSFileManager defaultManager] removeItemAtPath:good error:NULL];
    [[NSFileManager defaultManager] removeItemAtPath:bad error:NULL];
}

@end
