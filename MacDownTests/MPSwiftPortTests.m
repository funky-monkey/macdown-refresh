//
//  MPSwiftPortTests.m
//  MacDownTests
//
//  Behaviour of the Swift ports of small Objective-C categories. The expected
//  values were produced by running the original Objective-C implementations
//  (see git history) on the same inputs, so these pin the old behaviour.
//

#import <XCTest/XCTest.h>
#import "MacDown-Swift.h"

@interface MPSwiftPortTests : XCTestCase
@end


@implementation MPSwiftPortTests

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
