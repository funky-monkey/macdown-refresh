//
//  MPPreviewStyleTests.m
//  MacDownTests
//
//  The preview follows the editor theme: parsing theme files, the stylesheets generated from them,
//  and how the "Match editor theme" preference resolves.
//

#import <XCTest/XCTest.h>
#import "MacDown-Swift.h"

static NSString * const kDarkTheme =
    @"editor\nforeground: cccccc\nbackground: 2d2d2d\ncaret: cc99cc\n\n"
    @"editor-selection\nforeground: ffffff\nbackground: 515151\n\n"
    @"H1\nforeground: 66cccc\nfont-style: bold\n\n"
    @"STRONG\nforeground: f99157\nfont-style: bold\n\n"
    @"EMPH\nforeground: ffcc66\nfont-style: italic\n\n"
    @"LINK\nforeground: 99cc99\n\n"
    @"LIST_BULLET\nforeground: 6699cc\n\n"
    @"COMMENT\nforeground: 888888\n";

static NSString * const kLightPlainTheme =
    @"editor\nforeground: 000000\nbackground: ffffff\ncaret: 000000\n\nH1\nfont-style: bold\n";

@interface MPPreviewStyleTests : XCTestCase
@end

@implementation MPPreviewStyleTests

- (void)testParsesElementsAndProperties
{
    NSDictionary *theme = [MPPreviewStyle parseThemeText:kDarkTheme];
    XCTAssertEqualObjects(theme[@"editor"][@"background"], @"2d2d2d");
    XCTAssertEqualObjects(theme[@"editor"][@"foreground"], @"cccccc");
    XCTAssertEqualObjects(theme[@"H1"][@"foreground"], @"66cccc");
    XCTAssertEqualObjects(theme[@"H1"][@"font-style"], @"bold");
    XCTAssertEqualObjects(theme[@"LINK"][@"foreground"], @"99cc99");
    XCTAssertNil(theme[@"nonexistent"]);
}

- (void)testGeneratedStyleUsesTheThemeBackgroundAndForeground
{
    NSString *css = [MPPreviewStyle generatedCSSForThemeText:kDarkTheme name:@"Test Dark"];
    XCTAssertTrue([css containsString:@"background-color: #2d2d2d;"], @"%@", css);
    XCTAssertTrue([css containsString:@"color: #cccccc"], @"%@", css);
    XCTAssertTrue([css containsString:@"Test Dark"]);
}

- (void)testGeneratedStyleKeepsThemeColoursWhereTheyAreReadable
{
    NSString *css = [MPPreviewStyle generatedCSSForThemeText:kDarkTheme name:@"Test Dark"];
    XCTAssertTrue([css containsString:@"color: #66cccc"], @"heading colour: %@", css);
    XCTAssertTrue([css containsString:@"strong { color: #f99157; }"], @"%@", css);
    XCTAssertTrue([css containsString:@"em { color: #ffcc66; }"], @"%@", css);
    XCTAssertTrue([css containsString:@"a { color: #99cc99;"], @"%@", css);
}

- (void)testPlainLightThemeGetsReadableDefaults
{
    // Themes without colours for headings/links (like the Mou ones) still get a usable preview.
    NSString *css = [MPPreviewStyle generatedCSSForThemeText:kLightPlainTheme name:@"Test Plain"];
    XCTAssertTrue([css containsString:@"background-color: #ffffff;"], @"%@", css);
    XCTAssertTrue([css containsString:@"a { color: #0366d6;"], @"default light link: %@", css);
}

- (void)testUnreadableThemeColoursAreAdjusted
{
    // A heading colour that is nearly the background must not stay invisible.
    NSString *theme = @"editor\nforeground: ffffff\nbackground: 101010\n\nH1\nforeground: 111111\n";
    NSString *css = [MPPreviewStyle generatedCSSForThemeText:theme name:@"Test Low Contrast"];
    XCTAssertFalse([css containsString:@"color: #111111"], @"%@", css);
}

- (void)testPreferenceResolution
{
    // An explicit style is used as it is; "no style" stays "no style".
    XCTAssertEqualObjects([MPPreviewStyle resolvedStyleNameForPreference:@"GitHub2" editorTheme:@"Teal Deep"], @"GitHub2");
    XCTAssertNil([MPPreviewStyle resolvedStyleNameForPreference:nil editorTheme:@"Teal Deep"]);
    // Matching with no editor theme falls back to the default style.
    XCTAssertEqualObjects([MPPreviewStyle resolvedStyleNameForPreference:@"Match editor theme" editorTheme:nil], @"GitHub2");
    XCTAssertEqualObjects([MPPreviewStyle resolvedStyleNameForPreference:@"Match editor theme" editorTheme:@""], @"GitHub2");
}

- (void)testShippedThemesResolveToTheirOwnStyleAndOthersToGeneratedOnes
{
    // The ten Sand/Sepia/Teal/Xmas themes ship a stylesheet with the same name.
    NSString *sepia = [MPPreviewStyle resolvedStyleNameForPreference:@"Match editor theme" editorTheme:@"Sepia Parchment"];
    XCTAssertEqualObjects(sepia, @"Sepia Parchment");
    // Themes without one (here an older bundled theme) get a generated style next to the others.
    NSString *tomorrow = [MPPreviewStyle resolvedStyleNameForPreference:@"Match editor theme" editorTheme:@"Tomorrow"];
    XCTAssertEqualObjects(tomorrow, @"Generated/Tomorrow");
    // A theme that does not exist falls back to the default.
    NSString *missing = [MPPreviewStyle resolvedStyleNameForPreference:@"Match editor theme" editorTheme:@"No Such Theme"];
    XCTAssertEqualObjects(missing, @"GitHub2");
}

@end
