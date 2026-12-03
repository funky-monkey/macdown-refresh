//
//  MPTextDiffTests.m
//  MacDownTests
//
//  The line diff and merge behind "Show diff" (a document changed outside of the app).
//

#import <XCTest/XCTest.h>
#import "MacDown-Swift.h"

static NSArray<NSNumber *> *Mask(NSString *bits)
{
    NSMutableArray *mask = [NSMutableArray array];
    for (NSUInteger i = 0; i < bits.length; i++)
        [mask addObject:@([bits characterAtIndex:i] == '1')];
    return mask;
}

@interface MPTextDiffTests : XCTestCase
@end

@implementation MPTextDiffTests

- (void)testIdenticalTextsHaveNoChanges
{
    XCTAssertEqual([MPTextDiff changeCountForOldText:@"a\nb\nc" newText:@"a\nb\nc"], 0);
    XCTAssertEqual([MPTextDiff changeCountForOldText:@"" newText:@""], 0);
    XCTAssertEqualObjects([MPTextDiff mergeOldText:@"a\nb" newText:@"a\nb" acceptNew:@[]], @"a\nb");
}

- (void)testInsertion
{
    NSString *old = @"a\nb\nc", *new = @"a\nX\nb\nc";
    XCTAssertEqual([MPTextDiff changeCountForOldText:old newText:new], 1);
    XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(@"1")], new);
    XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(@"0")], old);
}

- (void)testDeletion
{
    NSString *old = @"a\nb\nc", *new = @"a\nc";
    XCTAssertEqual([MPTextDiff changeCountForOldText:old newText:new], 1);
    XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(@"1")], new);
    XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(@"0")], old);
}

- (void)testSeparateChangesCanBeChosenOneByOne
{
    NSString *old = @"1\n2\n3\n4\n5", *new = @"1\nTWO\n3\n4\nFIVE";
    XCTAssertEqual([MPTextDiff changeCountForOldText:old newText:new], 2);
    XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(@"10")], @"1\nTWO\n3\n4\n5");
    XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(@"01")], @"1\n2\n3\n4\nFIVE");
    XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(@"11")], new);
    XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(@"00")], old);
}

- (void)testAdjacentChangesAreOneChange
{
    // Three lines replaced by two: one block, not several.
    XCTAssertEqual([MPTextDiff changeCountForOldText:@"a\nb\nc\nd\ne" newText:@"a\nX\nY\ne"], 1);
}

- (void)testTrailingNewlineIsKept
{
    NSString *old = @"a\nb\n", *new = @"a\nc\n";
    XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(@"1")], new);
    XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(@"0")], old);
    // Only the final newline differs.
    XCTAssertEqual([MPTextDiff changeCountForOldText:@"a\nb" newText:@"a\nb\n"], 1);
    XCTAssertEqualObjects([MPTextDiff mergeOldText:@"a\nb" newText:@"a\nb\n" acceptNew:Mask(@"1")], @"a\nb\n");
}

- (void)testEmptyAndWholeFileChanges
{
    XCTAssertEqualObjects([MPTextDiff mergeOldText:@"" newText:@"a\nb" acceptNew:Mask(@"1")], @"a\nb");
    XCTAssertEqualObjects([MPTextDiff mergeOldText:@"" newText:@"a\nb" acceptNew:Mask(@"0")], @"");
    XCTAssertEqualObjects([MPTextDiff mergeOldText:@"a\nb" newText:@"" acceptNew:Mask(@"1")], @"");
    XCTAssertEqualObjects([MPTextDiff mergeOldText:@"x\ny" newText:@"p\nq\nr" acceptNew:Mask(@"1")], @"p\nq\nr");
}

- (void)testWindowsLineEndingsRoundTrip
{
    NSString *old = @"a\r\nb\r\nc", *new = @"a\r\nB\r\nc";
    XCTAssertEqual([MPTextDiff changeCountForOldText:old newText:new], 1);
    XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(@"1")], new);
    XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(@"0")], old);
}

- (void)testMissingChoicesDefaultToTheNewVersion
{
    NSString *old = @"1\n2\n3", *new = @"1\nX\n3";
    XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:@[]], new);
}

/// Accepting every change must give the new text and refusing every change the old text, for
/// thousands of random pairs (seeded, so the run is the same every time).
- (void)testRandomPairsMergeBackToEitherVersion
{
    __block uint64_t state = 0x9E3779B97F4A7C15ULL;
    NSUInteger (^next)(NSUInteger) = ^NSUInteger(NSUInteger bound) {
        state = state * 6364136223846793005ULL + 1442695040888963407ULL;
        return (NSUInteger)((state >> 33) % bound);
    };
    NSArray<NSString *> *alphabet = @[@"a", @"b", @"c", @"", @"line", @"# head", @"- item"];
    for (NSUInteger round = 0; round < 3000; round++)
    {
        NSMutableArray *oldLines = [NSMutableArray array], *newLines = [NSMutableArray array];
        for (NSUInteger i = next(9); i > 0; i--) [oldLines addObject:alphabet[next(alphabet.count)]];
        for (NSUInteger i = next(9); i > 0; i--) [newLines addObject:alphabet[next(alphabet.count)]];
        NSString *old = [oldLines componentsJoinedByString:@"\n"];
        NSString *new = [newLines componentsJoinedByString:@"\n"];

        NSInteger count = [MPTextDiff changeCountForOldText:old newText:new];
        NSMutableString *all = [NSMutableString string], *none = [NSMutableString string];
        for (NSInteger i = 0; i < count; i++) { [all appendString:@"1"]; [none appendString:@"0"]; }

        XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(all)], new,
                              @"accept all: %@ -> %@", old, new);
        XCTAssertEqualObjects([MPTextDiff mergeOldText:old newText:new acceptNew:Mask(none)], old,
                              @"keep all: %@ -> %@", old, new);
        XCTAssertEqual(count == 0, [old isEqualToString:new], @"no changes only when equal: %@ -> %@", old, new);
    }
}

@end
