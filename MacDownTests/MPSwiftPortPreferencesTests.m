//
//  MPSwiftPortPreferencesTests.m
//  MacDownTests
//
//  Behaviour of the preferences classes. These tests were first run against the
//  original Objective-C implementations and then kept, unchanged, for the Swift
//  ports: they pin the NSUserDefaults key and type of every MPPreferences
//  property, KVC/KVO access (as used by xib bindings), and the view controllers'
//  nib loading and MASPreferences identity.
//

#import <XCTest/XCTest.h>
#import <PAPreferences/PAPreferences.h>
#import "MacDown-Swift.h"
#if __has_include("MPPreferences.h")
#endif
#import <MASPreferences/MASPreferencesViewController.h>

@interface MPSwiftPortPreferencesTests : XCTestCase
@end


@implementation MPSwiftPortPreferencesTests
{
    NSDictionary *_snapshot;
}

// The tests write real preference keys; put every one back, also after a failure.
- (void)setUp
{
    [super setUp];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSMutableDictionary *snap = [NSMutableDictionary dictionary];
    for (NSArray *row in [self propertyTable])
        snap[row[0]] = [defaults objectForKey:row[0]] ?: [NSNull null];
    _snapshot = snap;
}

- (void)tearDown
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [_snapshot enumerateKeysAndObjectsUsingBlock:^(NSString *key, id v, BOOL *stop) {
        if (v == [NSNull null]) [defaults removeObjectForKey:key];
        else [defaults setObject:v forKey:key];
    }];
    [super tearDown];
}

// Every PAPreferences property: name, kind (B bool, S string, D double, I integer,
// U URL, M dictionary), a sample value.
- (NSArray *)propertyTable
{
    NSURL *url = [NSURL fileURLWithPath:@"/tmp/mp-prefs-test" isDirectory:NO];
    NSDictionary *font = @{@"name": @"Menlo-Regular", @"size": @13.5};
    NSMutableArray *rows = [NSMutableArray array];
    for (NSString *n in @[
        @"updateIncludesPreReleases", @"supressesUntitledDocumentOnLaunch",
        @"previewMode", @"createFileForLinkTarget",
        @"extensionIntraEmphasis", @"extensionTables", @"extensionFencedCode",
        @"extensionAutolink", @"extensionStrikethough", @"extensionUnderline",
        @"extensionSuperscript", @"extensionHighlight", @"extensionFootnotes",
        @"extensionQuote", @"extensionSmartyPants", @"markdownManualRender",
        @"editorAutoIncrementNumberedLists", @"editorConvertTabs",
        @"editorInsertPrefixInBlock", @"editorCompleteMatchingCharacters",
        @"editorSyncScrolling", @"editorSmartHome", @"editorWidthLimited",
        @"editorOnRight", @"editorShowWordCount", @"editorScrollsPastEnd",
        @"editorEnsuresNewlineAtEndOfFile", @"previewZoomRelativeToBaseFontSize",
        @"htmlDetectFrontMatter", @"htmlTaskList", @"htmlHardWrap", @"htmlMathJax",
        @"htmlMathJaxInlineDollar", @"htmlSyntaxHighlighting", @"htmlLineNumbers",
        @"htmlGraphviz", @"htmlMermaid", @"htmlWavedrom", @"htmlRendersTOC",
    ])
        [rows addObject:@[n, @"B", @YES]];
    for (NSString *n in @[
        @"firstVersionInstalled", @"latestVersionInstalled", @"editorStyleName",
        @"htmlTemplateName", @"htmlStyleName", @"htmlHighlightingThemeName",
    ])
        // Real names where the running app reacts to a change (theme loading).
        [rows addObject:@[n, @"S", @{
            @"editorStyleName": @"Tomorrow+", @"htmlStyleName": @"GitHub2",
            @"htmlTemplateName": @"Default",
        }[n] ?: [@"value-" stringByAppendingString:n]]];
    for (NSString *n in @[
        @"editorHorizontalInset", @"editorVerticalInset", @"editorLineSpacing",
        @"editorMaximumWidth",
    ])
        [rows addObject:@[n, @"D", @12.25]];
    for (NSString *n in @[
        @"editorWordCountType", @"editorUnorderedListMarkerType",
        @"htmlCodeBlockAccessory",
    ])
        [rows addObject:@[n, @"I", @2]];
    [rows addObject:@[@"htmlDefaultDirectoryUrl", @"U", url]];
    [rows addObject:@[@"editorBaseFontInfo", @"M", font]];
    return rows;
}

- (void)testEveryPropertyRoundTripsThroughUserDefaultsUnderItsOwnName
{
    MPPreferences *prefs = [MPPreferences sharedInstance];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSArray *rows = [self propertyTable];
    XCTAssertEqual(rows.count, 54u);

    // Open documents rebuild their editor when these change, and crash while no
    // theme is set: keep the theme valid and never leave these keys absent.
    NSSet *keep = [NSSet setWithObjects:@"editorStyleName", @"editorBaseFontInfo",
                   @"editorLineSpacing", nil];
    prefs.editorStyleName = @"Tomorrow+";

    NSMutableDictionary *saved = [NSMutableDictionary dictionary];
    for (NSArray *row in rows)
        saved[row[0]] = [defaults objectForKey:row[0]] ?: [NSNull null];

    for (NSArray *row in rows)
    {
        NSString *name = row[0], *kind = row[1];
        id value = row[2];
        if (![keep containsObject:name])
            [defaults removeObjectForKey:name];

        // Setter (through KVC, like bindings) writes the raw key.
        [prefs setValue:value forKey:name];
        id raw = [defaults objectForKey:name];
        if ([kind isEqualToString:@"U"])
        {
            // NSUserDefaults stores URLs as a relative-path plist string.
            XCTAssertEqualObjects([defaults URLForKey:name], value, @"%@", name);
            XCTAssertNotNil(raw, @"%@", name);
        }
        else if ([kind isEqualToString:@"B"])
        {
            XCTAssertEqualObjects(raw, @YES, @"%@", name);
            XCTAssertTrue([[defaults objectForKey:name] isKindOfClass:[NSNumber class]]);
        }
        else
            XCTAssertEqualObjects(raw, value, @"%@", name);

        // Getter reads it back.
        XCTAssertEqualObjects([prefs valueForKey:name], value, @"%@", name);

        // Writing the raw key is visible through the getter.
        if ([kind isEqualToString:@"B"])
        {
            [defaults setBool:NO forKey:name];
            XCTAssertEqualObjects([prefs valueForKey:name], @NO, @"%@", name);
        }
    }

    // Absent keys: nil / zero values.
    for (NSArray *row in rows)
    {
        if ([keep containsObject:row[0]]) continue;
        [defaults removeObjectForKey:row[0]];
        id v = [prefs valueForKey:row[0]];
        NSString *kind = row[1];
        if ([kind isEqualToString:@"B"])
            XCTAssertEqualObjects(v, @NO, @"%@", row[0]);
        else if ([kind isEqualToString:@"D"] || [kind isEqualToString:@"I"])
            XCTAssertEqualObjects(v, @0, @"%@", row[0]);
        else
            XCTAssertNil(v, @"%@", row[0]);
    }

    for (NSArray *row in rows)
    {
        id v = saved[row[0]];
        if (v == [NSNull null])
            [defaults removeObjectForKey:row[0]];
        else
            [defaults setObject:v forKey:row[0]];
    }
}

- (void)testSetterPostsChangeNotificationAndKVO
{
    MPPreferences *prefs = [MPPreferences sharedInstance];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    id saved = [defaults objectForKey:@"htmlGraphviz"];

    __block NSString *key = nil;
    id token = [[NSNotificationCenter defaultCenter]
        addObserverForName:PAPreferencesDidChangeNotification object:prefs
        queue:nil usingBlock:^(NSNotification *n) {
            key = n.userInfo[PAPreferencesChangedPropertyKey];
        }];

    NSMutableArray *observed = [NSMutableArray array];
    // PAPreferences resolves accessors lazily; resolve the setter before observing.
    prefs.htmlGraphviz = NO;
    // KVO as used by NSUserDefaultsController-less bindings through the property.
    [prefs addObserver:self forKeyPath:@"htmlGraphviz"
               options:NSKeyValueObservingOptionNew context:(__bridge void *)observed];
    prefs.htmlGraphviz = YES;
    [prefs removeObserver:self forKeyPath:@"htmlGraphviz"
                  context:(__bridge void *)observed];
    [[NSNotificationCenter defaultCenter] removeObserver:token];

    XCTAssertEqualObjects(key, @"htmlGraphviz");
    // Characterisation: the accessors PAPreferences adds at runtime do not send KVO
    // notifications, so observers (and bindings) are not told. Must stay that way.
    XCTAssertEqual(observed.count, 0u);

    if (saved) [defaults setObject:saved forKey:@"htmlGraphviz"];
    else [defaults removeObjectForKey:@"htmlGraphviz"];
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object
                        change:(NSDictionary *)change context:(void *)context
{
    [(__bridge NSMutableArray *)context addObject:change[NSKeyValueChangeNewKey]];
}

- (void)testComputedValues
{
    MPPreferences *prefs = [MPPreferences sharedInstance];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSDictionary *savedInfo = [defaults objectForKey:@"editorBaseFontInfo"];
    NSInteger savedType = prefs.editorUnorderedListMarkerType;

    prefs.editorBaseFontInfo = @{@"name": @"Menlo-Regular", @"size": @17};
    XCTAssertEqualObjects(prefs.editorBaseFontName, @"Menlo-Regular");
    XCTAssertEqual(prefs.editorBaseFontSize, 17.0);
    XCTAssertEqualObjects(prefs.editorBaseFont,
                          [NSFont fontWithName:@"Menlo-Regular" size:17]);

    prefs.editorBaseFont = [NSFont fontWithName:@"Courier" size:11.5];
    NSDictionary *info = [defaults objectForKey:@"editorBaseFontInfo"];
    XCTAssertEqualObjects(info[@"name"], @"Courier");
    XCTAssertEqualObjects(info[@"size"], @11.5);
    XCTAssertEqual(info.count, 2u);

    NSArray *markers = @[@"* ", @"+ ", @"- ", @"* ", @"* "];
    NSArray *types = @[@0, @1, @2, @3, @-1];
    for (NSUInteger i = 0; i < types.count; i++)
    {
        prefs.editorUnorderedListMarkerType = [types[i] integerValue];
        XCTAssertEqualObjects(prefs.editorUnorderedListMarker, markers[i]);
    }

    // No font info at all.
    [defaults removeObjectForKey:@"editorBaseFontInfo"];
    XCTAssertNil(prefs.editorBaseFontName);
    XCTAssertEqual(prefs.editorBaseFontSize, 0.0);

    prefs.editorUnorderedListMarkerType = savedType;
    if (savedInfo) [defaults setObject:savedInfo forKey:@"editorBaseFontInfo"];
    else [defaults removeObjectForKey:@"editorBaseFontInfo"];
}

- (void)testSuiteBackedConvenienceProperties
{
    MPPreferences *prefs = [MPPreferences sharedInstance];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *suite = @"nl.funky-monkey.macdown-refresh";
    NSArray *savedFiles = [defaults objectForKey:@"filesToOpenOnNextLaunch"
                                    inSuiteNamed:suite];
    NSString *savedPiped = [defaults objectForKey:@"pipedContentFileToOpenOnNextLaunch"
                                     inSuiteNamed:suite];

    prefs.filesToOpen = @[@"/tmp/a.md", @"/tmp/b.md"];
    prefs.pipedContentFileToOpen = @"/tmp/piped";
    XCTAssertEqualObjects(prefs.filesToOpen, (@[@"/tmp/a.md", @"/tmp/b.md"]));
    XCTAssertEqualObjects(prefs.pipedContentFileToOpen, @"/tmp/piped");
    XCTAssertEqualObjects([defaults objectForKey:@"filesToOpenOnNextLaunch"
                                    inSuiteNamed:suite],
                          (@[@"/tmp/a.md", @"/tmp/b.md"]));
    XCTAssertEqualObjects([defaults objectForKey:@"pipedContentFileToOpenOnNextLaunch"
                                    inSuiteNamed:suite], @"/tmp/piped");
    // Not stored under the standard domain.
    XCTAssertNil([defaults objectForKey:@"filesToOpen"]);

    prefs.filesToOpen = nil;
    prefs.pipedContentFileToOpen = nil;
    XCTAssertNil(prefs.filesToOpen);
    XCTAssertNil(prefs.pipedContentFileToOpen);

    [defaults setObject:savedFiles forKey:@"filesToOpenOnNextLaunch" inSuiteNamed:suite];
    [defaults setObject:savedPiped forKey:@"pipedContentFileToOpenOnNextLaunch"
           inSuiteNamed:suite];
}

- (void)testInitOnFreshInstallLoadsDefaultsAndPostsNotification
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSArray *defaultedKeys = @[@"extensionIntraEmphasis", @"extensionTables",
        @"extensionFencedCode", @"extensionFootnotes", @"editorBaseFontInfo",
        @"editorStyleName", @"editorHorizontalInset", @"editorVerticalInset",
        @"editorLineSpacing", @"editorSyncScrolling", @"htmlStyleName",
        @"htmlDefaultDirectoryUrl", @"editorMaximumWidth",
        @"editorAutoIncrementNumberedLists", @"editorInsertPrefixInBlock",
        @"htmlDetectFrontMatter", @"htmlTemplateName", @"firstVersionInstalled",
        @"latestVersionInstalled"];
    NSString *version = [NSBundle mainBundle].infoDictionary[@"CFBundleVersion"];

    // Existing installation: only the always-applied defaults, version bookkeeping.
    // (Open documents rebuild their editor on these keys: never leave them absent.)
    NSSet *editorKeys = [NSSet setWithObjects:@"editorBaseFontInfo", @"editorStyleName",
                         @"editorLineSpacing", @"editorHorizontalInset", @"editorVerticalInset", nil];
    for (NSString *k in defaultedKeys)
        if (![editorKeys containsObject:k]) [defaults removeObjectForKey:k];
    [defaults setObject:@"0.0.1" forKey:@"firstVersionInstalled"];
    [defaults setObject:@"Tomorrow+" forKey:@"editorStyleName"];
    [defaults setObject:@{@"name": @"Menlo-Regular", @"size": @9} forKey:@"editorBaseFontInfo"];
    [defaults setDouble:7 forKey:@"editorLineSpacing"];
    [defaults setDouble:4 forKey:@"editorHorizontalInset"];
    [defaults setDouble:5 forKey:@"editorVerticalInset"];
    MPPreferences *existing = [[MPPreferences alloc] init];
    XCTAssertEqualObjects(existing.firstVersionInstalled, @"0.0.1");
    XCTAssertEqualObjects(existing.latestVersionInstalled, version);
    XCTAssertEqual(existing.editorMaximumWidth, 1000.0);
    XCTAssertTrue(existing.editorAutoIncrementNumberedLists);
    XCTAssertTrue(existing.editorInsertPrefixInBlock);
    XCTAssertTrue(existing.htmlDetectFrontMatter);
    XCTAssertEqualObjects(existing.htmlTemplateName, @"Default");
    XCTAssertFalse(existing.extensionTables);          // fresh-install default not applied
    XCTAssertNil(existing.htmlStyleName);
    XCTAssertEqual(existing.editorLineSpacing, 7.0);
    XCTAssertEqual(existing.editorHorizontalInset, 4.0);
    XCTAssertEqualObjects(existing.editorBaseFontInfo[@"size"], @9);

    // Fresh installation.
    [defaults removeObjectForKey:@"firstVersionInstalled"];
    for (NSString *k in @[@"editorMaximumWidth", @"htmlTemplateName"])
        [defaults removeObjectForKey:k];
    XCTestExpectation *posted = [self expectationWithDescription:@"fresh install"];
    __block id sender = nil;
    id token = [[NSNotificationCenter defaultCenter]
        addObserverForName:MPDidDetectFreshInstallationNotification object:nil
        queue:nil usingBlock:^(NSNotification *n) { sender = n.object; [posted fulfill]; }];
    MPPreferences *fresh = [[MPPreferences alloc] init];
    XCTAssertEqualObjects(fresh.firstVersionInstalled, version);
    XCTAssertEqualObjects(fresh.latestVersionInstalled, version);
    XCTAssertTrue(fresh.extensionIntraEmphasis);
    XCTAssertTrue(fresh.extensionTables);
    XCTAssertTrue(fresh.extensionFencedCode);
    XCTAssertTrue(fresh.extensionFootnotes);
    XCTAssertFalse(fresh.extensionAutolink);
    XCTAssertEqualObjects(fresh.editorBaseFontInfo,
                          (@{@"name": @"Menlo-Regular", @"size": @14.0}));
    XCTAssertEqualObjects(fresh.editorStyleName, @"Tomorrow+");
    XCTAssertEqual(fresh.editorHorizontalInset, 15.0);
    XCTAssertEqual(fresh.editorVerticalInset, 30.0);
    XCTAssertEqual(fresh.editorLineSpacing, 3.0);
    XCTAssertTrue(fresh.editorSyncScrolling);
    // Changed on purpose: the preview follows the editor theme by default.
    XCTAssertEqualObjects(fresh.htmlStyleName, @"Match editor theme");
    XCTAssertEqualObjects(fresh.htmlDefaultDirectoryUrl,
                          [NSURL fileURLWithPath:NSHomeDirectory() isDirectory:YES]);
    XCTAssertEqual(fresh.editorMaximumWidth, 1000.0);
    XCTAssertEqualObjects(fresh.htmlTemplateName, @"Default");
    [self waitForExpectationsWithTimeout:2 handler:nil];
    [[NSNotificationCenter defaultCenter] removeObserver:token];
    XCTAssertTrue(sender == fresh);
}

- (void)testNamesAndSingleton
{
    XCTAssertEqualObjects(NSStringFromClass([MPPreferences class]), @"MPPreferences");
    XCTAssertTrue([MPPreferences sharedInstance] == [MPPreferences sharedInstance]);
    XCTAssertEqualObjects(NSStringFromClass([MPPreferences superclass]), @"PAPreferences");
    XCTAssertTrue([[MPPreferences sharedInstance] isMemberOfClass:[MPPreferences class]]);
    XCTAssertEqualObjects(MPDidDetectFreshInstallationNotification,
                          @"MPDidDetectFreshInstallationNotificationName");
    XCTAssertEqualObjects(MPDidRequestPreviewRenderNotification,
                          @"MPDidRequestPreviewRenderNotificationName");
    XCTAssertEqualObjects(MPDidRequestEditorSetupNotification,
                          @"MPDidRequestEditorSetupNotificationName");
    XCTAssertEqualObjects(MPDidRequestEditorSetupNotificationKeyName,
                          @"MPDidRequestEditorSetupNotificationKeyNameKey");
}

- (void)testViewControllers
{
    NSArray *rows = @[
        @[@"MPGeneralPreferencesViewController", @"GeneralPreferences", @"General",
          @"PreferencesGeneral", @[@"autoRenderingToggle"]],
        @[@"MPMarkdownPreferencesViewController", @"MarkdownPreferences", @"Markdown",
          @"PreferencesMarkdown", @[]],
        @[@"MPEditorPreferencesViewController", @"EditorPreferences", @"Editor",
          @"PreferencesEditor", @[@"fontPreviewField", @"themeSelect", @"themeFunctions"]],
        @[@"MPHtmlPreferencesViewController", @"HtmlPreferences", @"Rendering",
          @"PreferencesRendering",
          @[@"stylesheetSelect", @"stylesheetFunctions", @"highlightingThemeSelect"]],
        @[@"MPTerminalPreferencesViewController", @"TerminalPreferences", @"Terminal",
          @"PreferencesTerminal",
          @[@"supportIndicator", @"supportTextField", @"infoTextField",
            @"locationTextField", @"installUninstallButton"]],
    ];
    for (NSArray *row in rows)
    {
        Class cls = NSClassFromString(row[0]);
        XCTAssertNotNil(cls, @"%@", row[0]);
        MPPreferencesViewController *vc = [[cls alloc] init];
        XCTAssertEqualObjects(NSStringFromClass([vc class]), row[0]);
        XCTAssertTrue([vc isKindOfClass:[MPPreferencesViewController class]]);
        XCTAssertTrue([vc conformsToProtocol:@protocol(MASPreferencesViewController)]);
        XCTAssertEqualObjects(vc.nibName, row[0]);
        XCTAssertTrue(vc.preferences == [MPPreferences sharedInstance]);

        id<MASPreferencesViewController> mas = (id)vc;
        XCTAssertEqualObjects(mas.viewIdentifier, row[1]);
        XCTAssertEqualObjects(mas.toolbarItemLabel, row[2]);
        XCTAssertEqualObjects(mas.toolbarItemImage, [NSImage imageNamed:row[3]]);
        XCTAssertNotNil(mas.toolbarItemImage);

        [vc loadView];
        XCTAssertNotNil(vc.view, @"%@", row[0]);
        XCTAssertGreaterThanOrEqual(NSWidth(vc.view.frame), 560.0, @"%@", row[0]);
        XCTAssertGreaterThanOrEqual(NSHeight(vc.view.frame), vc.view.fittingSize.height - 0.5);
        for (NSString *outlet in row[4])
            XCTAssertNotNil([vc valueForKey:outlet], @"%@.%@", row[0], outlet);

        // Bindings in the xibs use key paths such as preferences.htmlGraphviz.
        XCTAssertNotNil([vc valueForKeyPath:@"preferences.htmlGraphviz"]);
        XCTAssertNotNil([vc valueForKeyPath:@"preferences.editorHorizontalInset"]);
    }

    for (NSString *action in @[@"updateWordCounterVisibility:"])
        XCTAssertTrue([NSClassFromString(@"MPGeneralPreferencesViewController")
                       instancesRespondToSelector:NSSelectorFromString(action)]);
    for (NSString *action in @[@"showFontPanel:", @"changeTheme:",
                               @"invokeStylesheetFunction:", @"changeFont:",
                               @"viewWillAppear",
                               @"control:textShouldEndEditing:"])
        XCTAssertTrue([NSClassFromString(@"MPEditorPreferencesViewController")
                       instancesRespondToSelector:NSSelectorFromString(action)], @"%@", action);
    for (NSString *action in @[@"changeStylesheet:", @"changeHighlightingTheme:",
                               @"invokeStylesheetFunction:", @"viewWillAppear"])
        XCTAssertTrue([NSClassFromString(@"MPHtmlPreferencesViewController")
                       instancesRespondToSelector:NSSelectorFromString(action)], @"%@", action);
    for (NSString *action in @[@"installShellUtility", @"uninstallShellUtility",
                               @"viewWillAppear"])
        XCTAssertTrue([NSClassFromString(@"MPTerminalPreferencesViewController")
                       instancesRespondToSelector:NSSelectorFromString(action)], @"%@", action);
}

- (void)testTerminalPaneInitialState
{
    MPPreferencesViewController *vc =
        [[NSClassFromString(@"MPTerminalPreferencesViewController") alloc] init];
    [vc loadView];
    [vc viewDidLoad];   // ensure the xib-loaded view hierarchy is initialised
    NSTextField *support = [vc valueForKey:@"supportTextField"];
    NSTextField *location = [vc valueForKey:@"locationTextField"];
    NSButton *button = [vc valueForKey:@"installUninstallButton"];
    XCTAssertEqualObjects(support.stringValue, @"Shell utility not installed");
    XCTAssertEqualObjects(location.stringValue, @"<Not installed>");
    XCTAssertEqualObjects(button.title, @"Install");
    XCTAssertEqual(button.action, NSSelectorFromString(@"installShellUtility"));
    XCTAssertTrue(button.target == vc);
    XCTAssertNil([vc valueForKey:@"shellUtilityURL"]);

    // Setting an URL switches the pane to the "installed" state.
    NSURL *url = [NSURL fileURLWithPath:@"/tmp/macdown-test-bin"];
    [vc setValue:url forKey:@"shellUtilityURL"];
    XCTAssertEqualObjects(support.stringValue, @"Shell utility installed");
    XCTAssertEqualObjects(location.stringValue, @"/tmp/macdown-test-bin");
    XCTAssertEqualObjects(location.font.fontName, [NSFont fontWithName:@"Menlo" size:12].fontName);
    XCTAssertEqualObjects(button.title, @"Uninstall");
    XCTAssertEqual(button.action, NSSelectorFromString(@"uninstallShellUtility"));
    [vc setValue:nil forKey:@"shellUtilityURL"];
    XCTAssertEqualObjects(button.title, @"Install");
}

- (void)testExportPanelAccessory
{
    NSViewController *vc =
        [[NSClassFromString(@"MPExportPanelAccessoryViewController") alloc] init];
    XCTAssertEqualObjects(NSStringFromClass([vc class]), @"MPExportPanelAccessoryViewController");
    XCTAssertEqualObjects(vc.nibName, @"MPExportPanelAccessoryViewController");
    [vc loadView];
    XCTAssertNotNil(vc.view);
    [vc setValue:@YES forKey:@"stylesIncluded"];
    [vc setValue:@YES forKey:@"highlightingIncluded"];
    XCTAssertEqualObjects([vc valueForKey:@"stylesIncluded"], @YES);
    XCTAssertEqualObjects([vc valueForKey:@"highlightingIncluded"], @YES);
    XCTAssertTrue([vc respondsToSelector:NSSelectorFromString(@"isStylesIncluded")]);
    XCTAssertTrue([vc respondsToSelector:NSSelectorFromString(@"setStylesIncluded:")]);
    XCTAssertTrue([vc respondsToSelector:NSSelectorFromString(@"isHighlightingIncluded")]);
}

@end
