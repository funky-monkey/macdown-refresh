//
//  MPSwiftPortViewsTests.m
//  MacDownTests
//
//  Behaviour of the Swift ports of the editor views: NSTextView+Autocomplete, MPEditorView
//  (and its line highlight category), MPDocumentSplitView and MPToolbarController.
//
//  The expected values were produced by running the original Objective-C implementations
//  (compiled from git history) on the same inputs, so these pin the old behaviour.
//  Draw code, drag and drop and mouse handling cannot be checked here.
//

#import <XCTest/XCTest.h>
#import "MacDown-Swift.h"

// ---- case runner (shared by the oracle and the unit test) ----

static NSString *MPEsc(NSString *s)
{
    if (!s) return @"nil";
    NSMutableString *m = [NSMutableString string];
    for (NSUInteger i = 0; i < s.length; i++) {
        unichar c = [s characterAtIndex:i];
        if (c == '\n') [m appendString:@"\\n"];
        else if (c == '\r') [m appendString:@"\\r"];
        else if (c == '\t') [m appendString:@"\\t"];
        else if (c == '\\') [m appendString:@"\\\\"];
        else if (c < 0x20 || c > 0x7e) [m appendFormat:@"\\u%04x", c];
        else [m appendFormat:@"%C", c];
    }
    return m;
}

static NSTextView *MPMakeView(NSString *text, NSUInteger loc, NSUInteger len, BOOL quoteSub)
{
    NSTextView *tv = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, 300, 300)];
    tv.automaticQuoteSubstitutionEnabled = quoteSub;
    tv.string = text;
    tv.selectedRange = NSMakeRange(loc, len);
    return tv;
}

/* desc: @[method, text, loc, len, arg1, arg2, flag] (flag: 1 = quote substitution on). */
static NSString *MPRunCase(NSArray *d)
{
    NSString *m = d[0], *text = d[1];
    NSUInteger loc = [d[2] unsignedIntegerValue], len = [d[3] unsignedIntegerValue];
    NSString *a = d[4], *b = d[5];
    BOOL flag = [d[6] boolValue];
    NSTextView *tv = MPMakeView(text, loc, len, flag);
    NSString *ret = @"-";
    @try {
        if ([m isEqual:@"sub"])
            ret = [tv substringInRange:NSMakeRange(loc, len) isSurroundedByPrefix:a suffix:b] ? @"Y" : @"N";
        else if ([m isEqual:@"tab"]) [tv insertSpacesForTab];
        else if ([m isEqual:@"cmcText"])
            ret = [tv completeMatchingCharactersForTextInRange:NSMakeRange(loc, len) withString:a strikethroughEnabled:[b boolValue]] ? @"Y" : @"N";
        else if ([m isEqual:@"cmc"])
            ret = [tv completeMatchingCharacterForText:a atLocation:loc] ? @"Y" : @"N";
        else if ([m isEqual:@"wrap"])
            [tv wrapTextInRange:NSMakeRange(loc, len) withPrefix:[a characterAtIndex:0] suffix:[b characterAtIndex:0]];
        else if ([m isEqual:@"wmc"])
            ret = [tv wrapMatchingCharactersOfCharacter:[a characterAtIndex:0] aroundTextInRange:NSMakeRange(loc, len) strikethroughEnabled:[b boolValue]] ? @"Y" : @"N";
        else if ([m isEqual:@"del"])
            ret = [tv deleteMatchingCharactersAround:loc] ? @"Y" : @"N";
        else if ([m isEqual:@"unis"])
            ret = [tv unindentForSpacesBefore:loc] ? @"Y" : @"N";
        else if ([m isEqual:@"tmp"])
            ret = [tv toggleForMarkupPrefix:a suffix:b] ? @"Y" : @"N";
        else if ([m isEqual:@"tbp"]) [tv toggleBlockWithPattern:a prefix:b];
        else if ([m isEqual:@"ind"]) [tv indentSelectedLinesWithPadding:a];
        else if ([m isEqual:@"unind"]) [tv unindentSelectedLines];
        else if ([m isEqual:@"map"]) ret = [tv insertMappedContent] ? @"Y" : @"N";
        else if ([m isEqual:@"list"]) ret = [tv completeNextListItem:[a boolValue]] ? @"Y" : @"N";
        else if ([m isEqual:@"bq"]) ret = [tv completeNextBlockquoteLine] ? @"Y" : @"N";
        else if ([m isEqual:@"indented"]) ret = [tv completeNextIndentedLine] ? @"Y" : @"N";
        else if ([m isEqual:@"hdr"]) [tv makeHeaderForSelectedLinesWithLevel:[a integerValue]];
        else return @"UNKNOWN METHOD";
    } @catch (NSException *e) {
        return [NSString stringWithFormat:@"EXC %@", e.name];
    }
    NSRange r = tv.selectedRange;
    return [NSString stringWithFormat:@"%@ [%lu,%lu] \"%@\"", ret, (unsigned long)r.location, (unsigned long)r.length, MPEsc(tv.string)];
}

static NSArray<NSString *> *MPSweepTexts(void)
{
    return @[
        @"", @"a", @" ", @"\n", @"abc", @"ab cd", @"hello world", @"*a*", @"**b**", @"***c***", @"_u_", @"`x`", @"==h==", @"~~s~~",
        @"<!--c-->", @"[l]()", @"![i]()", @"(a)", @"(", @"()", @"\"q\"", @"'s'", @"“q”", @"«q»", @"《q》", @"（x）",
        @"a\nb", @"a\n\nb", @"\na\n", @"line1\nline2\nline3", @"a\r\nb", @"a\rb",
        @"- a", @"- ", @"-", @"* b\n* c", @"+ x", @"  - nested", @"    - deep", @"1. one", @"9. nine\n10. ten", @"- [ ] todo", @"- [x] done", @"1. [ ] t",
        @"> q", @"> > qq", @">q", @"> a\n> b", @">", @"> ",
        @"    code", @"\tcode", @"  two", @"   three", @"     five", @"        eight", @"  a\n    b\n\tc",
        @"# H", @"## H2 x", @"###### six", @"plain\ntext", @"# a\n## b\nc", @"  \n  x\n\n",
        @"\U0001F600 e", @"a\U0001F600b", @"café", @"日本語\nテスト",
        @"x  ", @"x    ", @"abcd    ", @"ab   ", @"   \n   ",
    ];
}

static void MPAddDescs(NSMutableArray *out, NSString *method, NSArray *args, BOOL lenZeroOnly, NSUInteger maxTextLen)
{
    for (NSString *text in MPSweepTexts()) {
        NSUInteger L = text.length;
        if (L > maxTextLen) continue;
        for (NSUInteger loc = 0; loc <= L; loc++) {
            NSMutableOrderedSet *lens = [NSMutableOrderedSet orderedSetWithObject:@0];
            if (!lenZeroOnly) {
                if (L - loc >= 1) [lens addObject:@1];
                if (L - loc >= 2) [lens addObject:@(L - loc)];
            }
            for (NSNumber *len in lens)
                for (NSArray *ab in args)
                    [out addObject:@[method, text, @(loc), len, ab[0], ab[1], ab.count > 2 ? ab[2] : @0]];
        }
    }
}

static NSDictionary<NSString *, NSArray *> *MPSweepDescriptors(void)
{
    NSMutableDictionary *r = [NSMutableDictionary dictionary];
    #define ADD(name, zero, maxLen, ...) { NSMutableArray *o = [NSMutableArray array]; MPAddDescs(o, name, __VA_ARGS__, zero, maxLen); r[name] = o; }
    NSArray *pairs = @[@[@"*", @"*"], @[@"**", @"**"], @[@"<!--", @"-->"], @[@"", @""]];
    ADD(@"sub", NO, 4, pairs)
    ADD(@"tab", NO, 6, @[@[@"", @""]])
    NSMutableArray *strs = [NSMutableArray array];
    for (NSString *s in @[@"(", @"\"", @"~", @"a", @"\u201c", @"ab"])
        for (NSNumber *q in @[@0, @1])
            [strs addObject:@[s, @1, q]];
    NSMutableArray *strsNoStrike = strs;
    for (NSString *s in @[@"(", @"~"])
        for (NSNumber *q in @[@0, @1])
            [strsNoStrike addObject:@[s, @0, q]];
    ADD(@"cmcText", NO, 2, strsNoStrike)
    NSMutableArray *cmcArgs = [NSMutableArray array];
    for (NSString *s in @[@"(", @")", @"'", @"\"", @"a", @"\u201d"])
        for (NSNumber *q in @[@0, @1])
            [cmcArgs addObject:@[s, @"", q]];
    ADD(@"cmc", YES, 3, cmcArgs)
    NSMutableArray *wrapArgs = [NSMutableArray array];
    for (NSString *s in @[@"(", @"'", @"*", @"~", @"a", @"\u201c"])
        for (NSNumber *st in @[@0, @1])
            [wrapArgs addObject:@[s, st]];
    ADD(@"wmc", NO, 2, wrapArgs)
    ADD(@"wrap", NO, 3, (@[@[@"(", @")"], @[@"*", @"*"], @[@"“", @"”"]]))
    ADD(@"del", YES, 8, @[@[@"", @""]])
    ADD(@"unis", YES, 8, @[@[@"", @""]])
    ADD(@"tmp", NO, 4, pairs)
    ADD(@"tbp", NO, 6, (@[@[@"^[0-9]+ \\S", @"1. "], @[@"^[\\*\\+-] \\S", @"- "], @[@"^> \\S", @"> "]]))
    ADD(@"ind", NO, 6, (@[@[@"    ", @""], @[@"\t", @""], @[@"", @""]]))
    ADD(@"unind", NO, 6, @[@[@"", @""]])
    ADD(@"map", YES, 2, @[@[@"", @""]])
    ADD(@"list", YES, 9, (@[@[@0, @""], @[@1, @""]]))
    ADD(@"bq", NO, 6, @[@[@"", @""]])
    ADD(@"indented", NO, 6, @[@[@"", @""]])
    ADD(@"hdr", NO, 6, (@[@[@0, @""], @[@1, @""], @[@3, @""]]))
    #undef ADD
    return r;
}

static uint64_t MPFnv(uint64_t h, NSString *s)
{
    const char *p = s.UTF8String;
    while (*p) { h ^= (uint8_t)*p++; h *= 1099511628211ULL; }
    h ^= 0xff; h *= 1099511628211ULL;
    return h;
}

/* "count digest" for one method's sweep. */
static NSString *MPSweepDigest(NSString *method, NSUInteger *excCount)
{
    NSArray *descs = MPSweepDescriptors()[method];
    uint64_t h = 14695981039346656037ULL;
    NSUInteger exc = 0;
    for (NSArray *d in descs) {
        NSString *res = MPRunCase(d);
        if ([res hasPrefix:@"EXC"]) exc++;
        h = MPFnv(h, res);
    }
    if (excCount) *excCount = exc;
    return [NSString stringWithFormat:@"%lu %016llx", (unsigned long)descs.count, (unsigned long long)h];
}

static NSArray<NSArray *> *MPPinnedCases(void)
{
    return @[
        // insertSpacesForTab
        @[@"tab", @"", @0, @0, @"", @"", @0],
        @[@"tab", @"ab", @2, @0, @"", @"", @0],
        @[@"tab", @"abcd", @4, @0, @"", @"", @0],
        @[@"tab", @"x\nab", @4, @0, @"", @"", @0],
        @[@"tab", @"abc", @1, @2, @"", @"", @0],
        // matching characters
        @[@"cmcText", @"", @0, @0, @"(", @1, @0],
        @[@"cmcText", @"ab", @1, @0, @"(", @1, @0],
        @[@"cmcText", @"a b", @2, @0, @"\"", @1, @0],
        @[@"cmcText", @"a b", @2, @0, @"\"", @1, @1],
        @[@"cmcText", @"a b", @2, @0, @"'", @1, @1],
        @[@"cmcText", @"a b", @1, @0, @"'", @1, @0],
        @[@"cmcText", @"()", @1, @0, @")", @1, @0],
        @[@"cmcText", @"«»", @1, @0, @"»", @1, @0],
        @[@"cmcText", @"x", @0, @1, @"*", @1, @0],
        @[@"cmcText", @"x", @0, @1, @"~", @0, @0],
        @[@"cmcText", @"x", @0, @1, @"~", @1, @0],
        @[@"cmcText", @"word", @0, @4, @"(", @1, @0],
        @[@"cmcText", @"word", @0, @4, @"《", @1, @0],
        @[@"cmcText", @"word", @0, @4, @"a", @1, @0],
        @[@"cmcText", @"word", @0, @0, @"ab", @1, @0],
        @[@"wrap", @"word", @1, @2, @"(", @")", @0],
        @[@"del", @"()", @1, @0, @"", @"", @0],
        @[@"del", @"「」", @1, @0, @"", @"", @0],
        @[@"del", @"(]", @1, @0, @"", @"", @0],
        @[@"del", @"()", @0, @0, @"", @"", @0],
        @[@"del", @"()", @2, @0, @"", @"", @0],
        @[@"unis", @"        x", @8, @0, @"", @"", @0],
        @[@"unis", @"      ", @6, @0, @"", @"", @0],
        @[@"unis", @"  a   ", @6, @0, @"", @"", @0],
        @[@"unis", @" ", @1, @0, @"", @"", @0],
        // markup toggling
        @[@"tmp", @"word", @0, @4, @"**", @"**", @0],
        @[@"tmp", @"**word**", @2, @4, @"**", @"**", @0],
        @[@"tmp", @"*word*", @1, @4, @"*", @"*", @0],
        @[@"tmp", @"**word**", @2, @4, @"*", @"*", @0],
        @[@"tmp", @"***word***", @3, @4, @"*", @"*", @0],
        @[@"tmp", @"x", @1, @0, @"`", @"`", @0],
        @[@"tmp", @"a b", @2, @1, @"[", @"]()", @0],
        @[@"tmp", @"<!--c-->", @4, @1, @"<!--", @"-->", @0],
        // block toggling
        @[@"tbp", @"one\ntwo", @0, @7, @"^[0-9]+ \\S", @"1. ", @0],
        @[@"tbp", @"1. one\n1. two", @0, @13, @"^[0-9]+ \\S", @"1. ", @0],
        @[@"tbp", @"- a\n- b\n", @0, @3, @"^[\\*\\+-] \\S", @"- ", @0],
        @[@"tbp", @"a\n\nb", @0, @4, @"^> \\S", @"> ", @0],
        @[@"tbp", @"> a\n\n> b", @0, @8, @"^> \\S", @"> ", @0],
        @[@"tbp", @"", @0, @0, @"^> \\S", @"> ", @0],
        @[@"tbp", @"\n", @0, @0, @"^> \\S", @"> ", @0],
        @[@"tbp", @"abc", @1, @0, @"(", @"> ", @0],
        // indent/unindent
        @[@"ind", @"a\nb", @0, @3, @"    ", @"", @0],
        @[@"ind", @"a\nb\n", @0, @4, @"    ", @"", @0],
        @[@"ind", @"a\n\nb", @1, @3, @"\t", @"", @0],
        @[@"ind", @"", @0, @0, @"  ", @"", @0],
        @[@"unind", @"    a\n  b\n\tc", @0, @13, @"", @"", @0],
        @[@"unind", @"\ta", @1, @0, @"", @"", @0],
        @[@"unind", @"a", @0, @0, @"", @"", @0],
        @[@"unind", @"    ", @4, @0, @"", @"", @0],
        // lists
        @[@"list", @"- a", @3, @0, @0, @"", @0],
        @[@"list", @"- ", @2, @0, @0, @"", @0],
        @[@"list", @"- [ ] t", @7, @0, @0, @"", @0],
        @[@"list", @"- [x] t", @7, @0, @0, @"", @0],
        @[@"list", @"1. one", @6, @0, @1, @"", @0],
        @[@"list", @"1. one", @6, @0, @0, @"", @0],
        @[@"list", @"9. nine", @7, @0, @1, @"", @0],
        @[@"list", @"1. ", @3, @0, @1, @"", @0],
        @[@"list", @"  * nested", @10, @0, @0, @"", @0],
        @[@"list", @"* a\n* b", @3, @0, @0, @"", @0],
        @[@"list", @"plain", @5, @0, @0, @"", @0],
        @[@"list", @"a\n- b", @5, @0, @0, @"", @0],
        @[@"list", @"- a", @3, @1, @0, @"", @0],
        @[@"list", @"", @0, @0, @0, @"", @0],
        @[@"list", @"1. [ ] t", @8, @0, @1, @"", @0],
        // blockquote, indented
        @[@"bq", @"> q", @3, @0, @"", @"", @0],
        @[@"bq", @"> > qq", @6, @0, @"", @"", @0],
        @[@"bq", @">q", @2, @0, @"", @"", @0],
        @[@"bq", @"> ", @2, @0, @"", @"", @0],
        @[@"bq", @"x", @1, @0, @"", @"", @0],
        @[@"bq", @"> a\n> b", @3, @0, @"", @"", @0],
        @[@"indented", @"    code", @8, @0, @"", @"", @0],
        @[@"indented", @"  \tx", @4, @0, @"", @"", @0],
        @[@"indented", @"code", @4, @0, @"", @"", @0],
        @[@"indented", @"    ", @4, @0, @"", @"", @0],
        // headers
        @[@"hdr", @"text", @0, @0, @1, @"", @0],
        @[@"hdr", @"# text", @2, @0, @2, @"", @0],
        @[@"hdr", @"### text", @0, @0, @0, @"", @0],
        @[@"hdr", @"a\n\nb", @0, @4, @1, @"", @0],
        @[@"hdr", @"a\n## b\n  \nc", @0, @11, @3, @"", @0],
        @[@"hdr", @"", @0, @0, @1, @"", @0],
        @[@"hdr", @"  ", @1, @0, @1, @"", @0],
        @[@"hdr", @"x", @0, @0, @6, @"", @0],
        // surrounded
        @[@"sub", @"*a*", @1, @1, @"*", @"*", @0],
        @[@"sub", @"**a**", @2, @1, @"*", @"*", @0],
        @[@"sub", @"***a***", @3, @1, @"*", @"*", @0],
        @[@"sub", @"a", @0, @1, @"*", @"*", @0],
        // selections that cut a surrogate pair in half
        @[@"tmp", @"a\U0001F600b", @0, @2, @"*", @"*", @0],
        @[@"tmp", @"a\U0001F600b", @2, @1, @"*", @"*", @0],
        @[@"cmcText", @"a\U0001F600b", @1, @1, @"(", @1, @0],
        @[@"cmcText", @"a\U0001F600b", @2, @1, @"*", @1, @0],
        @[@"ind", @"\U0001F600\n\U0001F600", @0, @3, @"  ", @"", @0],
        @[@"unind", @"  \U0001F600\n\t\U0001F600", @0, @8, @"", @"", @0],
        // mapped content: not in the map / too long
        @[@"map", @"definitely-not-in-the-map", @0, @0, @"", @"", @0],
        @[@"map", @"zzz", @0, @0, @"", @"", @0],
    ];
}

// ---- view/toolbar behaviour (shared by the oracle and the unit test) ----

static NSString *MPRect(NSRect r) { return [NSString stringWithFormat:@"{%g,%g,%g,%g}", r.origin.x, r.origin.y, r.size.width, r.size.height]; }
static NSString *MPRGBA(NSColor *c) {
    if (!c) return @"nil";
    NSColor *r = [c colorUsingColorSpace:[NSColorSpace genericRGBColorSpace]];
    return [NSString stringWithFormat:@"%.4f,%.4f,%.4f,%.4f", r.redComponent, r.greenComponent, r.blueComponent, r.alphaComponent];
}

static NSArray<NSString *> *MPViewsBehaviourLines(void)
{
    NSMutableArray *out = [NSMutableArray array];
    #define LOG(...) [out addObject:[NSString stringWithFormat:__VA_ARGS__]]

    // MPToolbarController (identifiers only: labels are localized).
    MPToolbarController *tc = [[MPToolbarController alloc] init];
    NSToolbar *toolbar = [[NSToolbar alloc] initWithIdentifier:@"x"];
    LOG(@"allowed=%@", [[tc toolbarAllowedItemIdentifiers:toolbar] componentsJoinedByString:@","]);
    LOG(@"selectable=%@", [[tc toolbarSelectableItemIdentifiers:toolbar] componentsJoinedByString:@","]);
    LOG(@"default=%@", [[tc toolbarDefaultItemIdentifiers:toolbar] componentsJoinedByString:@","]);
    for (NSString *ident in @[@"shift-left", @"indent-group", @"bold", @"layout", @"strikethrough", @"nope"]) {
        NSToolbarItem *item = [tc toolbar:toolbar itemForItemIdentifier:ident willBeInsertedIntoToolbar:YES];
        LOG(@"item %@: %@ %@ view=%@ subitems=%lu", ident, item ? NSStringFromClass([item class]) : @"nil",
            item.itemIdentifier ?: @"-", item.view ? NSStringFromClass([item.view class]) : @"nil",
            (unsigned long)([item isKindOfClass:[NSToolbarItemGroup class]] ? [(NSToolbarItemGroup *)item subitems].count : 0));
    }
    NSToolbarItem *layout = [tc toolbar:toolbar itemForItemIdentifier:@"layout" willBeInsertedIntoToolbar:NO];
    NSPopUpButton *popup = (NSPopUpButton *)layout.view;
    LOG(@"layout popup items=%ld pullsDown=%d actions=%@,%@ frame=%@", (long)popup.numberOfItems, popup.pullsDown,
        NSStringFromSelector([popup itemAtIndex:1].action), NSStringFromSelector([popup itemAtIndex:2].action), MPRect(popup.frame));
    NSToolbarItem *bold = [tc toolbar:toolbar itemForItemIdentifier:@"strikethrough" willBeInsertedIntoToolbar:NO];
    NSToolbarItemGroup *group = (NSToolbarItemGroup *)[tc toolbar:toolbar itemForItemIdentifier:@"text-formatting-group" willBeInsertedIntoToolbar:NO];
    NSSegmentedControl *seg = (NSSegmentedControl *)group.view;
    LOG(@"group segments=%ld style=%ld tracking=%ld id=%@ maxSize=%@ target=%d action=%@ width0=%g",
        (long)seg.segmentCount, (long)seg.segmentStyle, (long)seg.trackingMode, seg.identifier,
        NSStringFromSize(group.maxSize), seg.target == tc, NSStringFromSelector(seg.action), [seg widthForSegment:0]);
    NSButton *button = (NSButton *)bold.view;
    NSToolbarItem *sub0 = group.subitems[0];
    LOG(@"group subitems=%@ action0=%@ target0=%@", [[group.subitems valueForKey:@"itemIdentifier"] componentsJoinedByString:@","], NSStringFromSelector(sub0.action), sub0.target ?: @"nil");
    LOG(@"strikethrough button frame=%@ bezel=%ld action=%@ scaling=%ld", MPRect(button.frame), (long)button.bezelStyle,
        NSStringFromSelector(button.action), (long)button.imageScaling);
    LOG(@"outlet document=%@", [tc valueForKey:@"document"] ?: @"nil");

    // MPDocumentSplitView
    MPDocumentSplitView *sv = [[MPDocumentSplitView alloc] initWithFrame:NSMakeRect(0, 0, 1001, 100)];
    sv.vertical = YES;
    sv.dividerStyle = NSSplitViewDividerStyleThin;
    NSView *a = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 500, 100)];
    NSView *b = [[NSView alloc] initWithFrame:NSMakeRect(501, 0, 500, 100)];
    [sv addSubview:a];
    [sv addSubview:b];
    LOG(@"split ratio0=%.6f thickness=%g", sv.dividerLocation, sv.dividerThickness);
    for (NSNumber *ratio in @[@0.25, @0.5, @-1, @7, @0.333, @1, @0]) {
        sv.dividerLocation = ratio.doubleValue;
        LOG(@"split set %@ -> ratio=%.6f a=%@ b=%@", ratio, sv.dividerLocation, MPRect(a.frame), MPRect(b.frame));
    }
    sv.dividerLocation = 0.4;
    [sv swapViews];
    LOG(@"split swapped first=%d second=%d ratio=%.6f", sv.subviews[0] == b, sv.subviews[1] == a, sv.dividerLocation);
    NSColor *super0 = sv.dividerColor;
    NSColorSpace *grgb = [NSColorSpace genericRGBColorSpace];
    CGFloat rc[] = {1, 0, 0, 1}, bc[] = {0, 0, 1, 1};
    NSColor *red = [NSColor colorWithColorSpace:grgb components:rc count:4];
    NSColor *blue = [NSColor colorWithColorSpace:grgb components:bc count:4];
    sv.dividerColor = red;
    LOG(@"split red color=%@ identical=%d", MPRGBA(sv.dividerColor), sv.dividerColor == red);
    NSColor *red2 = [NSColor colorWithColorSpace:grgb components:rc count:4];
    sv.dividerColor = red2;
    LOG(@"split equal red keeps first=%d", sv.dividerColor == red);
    sv.dividerColor = blue;
    LOG(@"split blue color=%@", MPRGBA(sv.dividerColor));
    sv.dividerColor = nil;
    LOG(@"split nil color=%@ same=%d", MPRGBA(sv.dividerColor), [sv.dividerColor isEqual:super0]);

    // MPEditorView
    MPEditorView *ed = [[MPEditorView alloc] initWithFrame:NSMakeRect(0, 0, 400, 300)];
    LOG(@"editor initial scrollsPastEnd=%d contentRect=%@ line=%@ col=%@ color=%@", ed.scrollsPastEnd, MPRect(ed.contentRect),
        ed.insertionPointLine ?: @"nil", ed.insertionPointColumn ?: @"nil", MPRGBA(ed.lineHighlightColor));
    ed.string = @"first\nsecond line\nthird";
    LOG(@"editor set string sel=%@", NSStringFromRange(ed.selectedRange));
    ed.insertionPointLine = @2;
    ed.insertionPointColumn = @4;
    ed.string = @"first\nsecond line\nthird";
    LOG(@"editor line2 col4 sel=%@", NSStringFromRange(ed.selectedRange));
    for (NSArray *lc in @[@[@1, @1], @[@3, @2], @[@2, @1], @[@1, @6], @[@4, @1], @[@0, @1]]) {
        [ed placeInsertionPointAtLine:lc[0] column:lc[1]];
        LOG(@"editor place %@:%@ sel=%@", lc[0], lc[1], NSStringFromRange(ed.selectedRange));
    }
    [ed placeInsertionPointAtLine:nil column:nil];
    LOG(@"editor place nil sel=%@", NSStringFromRange(ed.selectedRange));
    [ed placeInsertionPointAtLine:@2 column:nil];
    LOG(@"editor place 2:nil sel=%@", NSStringFromRange(ed.selectedRange));
    [ed placeInsertionPointAtLine:nil column:@3];
    LOG(@"editor place nil:3 sel=%@", NSStringFromRange(ed.selectedRange));
    ed.scrollsPastEnd = YES;
    LOG(@"editor scrollsPastEnd=%d contentRect(before runloop)=%@", ed.scrollsPastEnd, MPRect(ed.contentRect));
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
    LOG(@"editor contentRect(after runloop) width>0=%d", ed.contentRect.size.width > 0);
    ed.scrollsPastEnd = NO;
    LOG(@"editor off contentRect=%@ frame=%@", MPRect(ed.contentRect), MPRect(ed.frame));
    CGFloat wc[] = {1, 1, 1, 1};
    ed.backgroundColor = [NSColor colorWithColorSpace:grgb components:wc count:4];
    ed.selectedTextAttributes = @{NSBackgroundColorAttributeName: blue};
    [ed updateLineHighlightColor];
    LOG(@"editor highlight color=%@", MPRGBA(ed.lineHighlightColor));
    ed.selectedTextAttributes = @{};
    ed.lineHighlightColor = red;
    [ed updateLineHighlightColor];
    LOG(@"editor highlight color without selection color=%@", MPRGBA(ed.lineHighlightColor));
    LOG(@"editor delegate=%d", ed.delegate != nil);
    [ed awakeFromNib];
    LOG(@"editor delegate after awakeFromNib=%d registered=%d", ed.delegate == ed,
        [ed.registeredDraggedTypes containsObject:NSPasteboardTypeFileURL]);

    LOG(@"editor overrides drawViewBackgroundInRect:=%d", [MPEditorView instanceMethodForSelector:@selector(drawViewBackgroundInRect:)] != [NSTextView instanceMethodForSelector:@selector(drawViewBackgroundInRect:)]);
    #undef LOG
    return out;
}

@interface MPSwiftPortViewsTests : XCTestCase
@end


@implementation MPSwiftPortViewsTests

#pragma mark - NSTextView+Autocomplete

// Results of the pinned cases (return value, selection, resulting text), in the order of MPPinnedCases().
- (void)testAutocompletePinnedCases
{
    NSArray<NSString *> *expected = @[
        @"- [4,0] \"    \"",
        @"- [4,0] \"ab  \"",
        @"- [8,0] \"abcd    \"",
        @"- [6,0] \"x\\nab  \"",
        @"- [4,0] \"a   \"",
        @"Y [1,0] \"()\"",
        @"N [1,0] \"ab\"",
        @"N [2,0] \"a b\"",
        @"N [2,0] \"a b\"",
        @"N [2,0] \"a b\"",
        @"N [1,0] \"a b\"",
        @"Y [2,0] \"()\"",
        @"Y [2,0] \"\\u00ab\\u00bb\"",
        @"Y [1,1] \"*x*\"",
        @"N [0,1] \"x\"",
        @"Y [1,1] \"~x~\"",
        @"Y [1,4] \"(word)\"",
        @"Y [1,4] \"\\u300aword\\u300b\"",
        @"N [0,4] \"word\"",
        @"N [0,0] \"word\"",
        @"- [2,2] \"w(or)d\"",
        @"Y [0,0] \"\"",
        @"Y [0,0] \"\"",
        @"N [1,0] \"(]\"",
        @"N [0,0] \"()\"",
        @"N [2,0] \"()\"",
        @"Y [4,0] \"    x\"",
        @"Y [4,0] \"    \"",
        @"Y [4,0] \"  a \"",
        @"N [1,0] \" \"",
        @"Y [2,4] \"**word**\"",
        @"N [0,4] \"word\"",
        @"N [0,4] \"word\"",
        @"Y [3,4] \"***word***\"",
        @"N [2,4] \"**word**\"",
        @"Y [2,0] \"x``\"",
        @"Y [3,1] \"a [b]()\"",
        @"N [0,1] \"c\"",
        @"- [3,10] \"1. one\\n1. two\"",
        @"- [3,16] \"1. 1. one\\n1. 1. two\"",
        @"- [0,3] \"a\\n- b\\n\"",
        @"- [2,6] \"> a\\n> \\n> b\"",
        @"- [2,10] \"> > a\\n> \\n> > b\"",
        @"- [2,0] \"> \"",
        @"- [2,0] \"> \\n\"",
        @"- [0,0] \"c\"",
        @"- [4,7] \"    a\\n    b\"",
        @"- [4,8] \"    a\\n    b\\n\"",
        @"- [2,4] \"\\ta\\n\\t\\n\\tb\"",
        @"- [0,0] \"\"",
        @"- [5,0] \"a\\nb\\nc\"",
        @"- [0,0] \"a\"",
        @"- [0,0] \"a\"",
        @"- [0,0] \"    \"",
        @"Y [6,0] \"- a\\n- \"",
        @"Y [1,0] \"\\n\"",
        @"Y [14,0] \"- [ ] t\\n- [ ] \"",
        @"Y [14,0] \"- [x] t\\n- [ ] \"",
        @"Y [10,0] \"1. one\\n2. \"",
        @"Y [10,0] \"1. one\\n1. \"",
        @"Y [12,0] \"9. nine\\n10. \"",
        @"Y [1,0] \"\\n\"",
        @"Y [15,0] \"  * nested\\n  * \"",
        @"Y [6,0] \"* a\\n* \\n* b\"",
        @"N [5,0] \"plain\"",
        @"Y [8,0] \"a\\n- b\\n- \"",
        @"Y [6,0] \"- a\\n- \"",
        @"N [0,0] \"\"",
        @"Y [16,0] \"1. [ ] t\\n2. [ ] \"",
        @"Y [6,0] \"> q\\n> \"",
        @"Y [11,0] \"> > qq\\n> > \"",
        @"Y [4,0] \">q\\n>\"",
        @"Y [5,0] \"> \\n> \"",
        @"N [1,0] \"x\"",
        @"Y [6,0] \"> a\\n> \\n> b\"",
        @"Y [13,0] \"    code\\n    \"",
        @"Y [8,0] \"  \\tx\\n  \\t\"",
        @"N [4,0] \"code\"",
        @"Y [9,0] \"    \\n    \"",
        @"- [2,0] \"# text\"",
        @"- [3,0] \"## text\"",
        @"- [4,0] \"text\"",
        @"- [2,6] \"# a\\n\\n# b\"",
        @"- [4,16] \"### a\\n### b\\n  \\n### c\"",
        @"- [2,0] \"# \"",
        @"- [3,0] \"#   \"",
        @"- [7,0] \"###### x\"",
        @"Y [1,1] \"*a*\"",
        @"N [2,1] \"**a**\"",
        @"Y [3,1] \"***a***\"",
        @"N [0,1] \"a\"",
        @"Y [1,2] \"*a\\ud83d*\\ude00b\"",
        @"Y [2,2] \"a*\\ud83d\\ude00*b\"",
        @"Y [2,1] \"a(\\ud83d)\\ude00b\"",
        @"Y [3,1] \"a\\ud83d*\\ude00*b\"",
        @"- [2,3] \"  \\ud83d\\ude00\\n\\ud83d\\ude00\"",
        @"- [5,0] \"\\ud83d\\ude00\\n\\ud83d\\ude00\"",
        @"N [0,0] \"definitely-not-in-the-map\"",
        @"N [0,0] \"zzz\"",
    ];
    NSArray<NSArray *> *cases = MPPinnedCases();
    XCTAssertEqual(cases.count, expected.count);
    for (NSUInteger i = 0; i < cases.count && i < expected.count; i++)
        XCTAssertEqualObjects(MPRunCase(cases[i]), expected[i], @"%@", cases[i]);
}

// "count digest" of the results of broad sweeps over texts, selections and arguments.
- (void)testAutocompleteSweeps
{
    NSDictionary<NSString *, NSString *> *expected = @{
        @"bq": @"463 641e3503e50b6de8",
        @"cmc": @"1212 486c839804e78e69",
        @"cmcText": @"688 b61ea481831b19c1",
        @"del": @"303 930cfb57e5b27189",
        @"hdr": @"1389 4fdb0220e12c0d48",
        @"ind": @"1389 3e7a0f013f207dd4",
        @"indented": @"463 3d4dba4917c27f5c",
        @"list": @"626 6d1bf624023ef2e6",
        @"map": @"25 163fdf866be40dfb",
        @"sub": @"1096 33e0c023b694394a",
        @"tab": @"463 682f9b4edc2e5818",
        @"tbp": @"1389 4faa037cb1e81765",
        @"tmp": @"1096 6f9a319e9368eb6a",
        @"unind": @"463 68efc81438b034b8",
        @"unis": @"303 493e0291b76a3bd1",
        @"wmc": @"516 9af74010ceba9321",
        @"wrap": @"642 8bc77620cd83aa86",
    };
    XCTAssertEqualObjects([NSSet setWithArray:expected.allKeys], [NSSet setWithArray:MPSweepDescriptors().allKeys]);
    for (NSString *method in expected)
        XCTAssertEqualObjects(MPSweepDigest(method, NULL), expected[method], @"%@", method);
}

#pragma mark - MPEditorView, MPDocumentSplitView, MPToolbarController

- (void)testViewsBehaviour
{
    NSArray<NSString *> *expected = @[
        @"allowed=indent-group,text-formatting-group,heading-group,list-group,blockquote,code,link,image,copy-html,comment,highlight,strikethrough,layout",
        @"selectable=indent-group,text-formatting-group,heading-group,list-group,blockquote,code,link,image,copy-html,comment,highlight,strikethrough,layout",
        @"default=indent-group,text-formatting-group,heading-group,NSToolbarFlexibleSpaceItem,list-group,NSToolbarFlexibleSpaceItem,blockquote,code,NSToolbarFlexibleSpaceItem,link,image,NSToolbarFlexibleSpaceItem,copy-html,NSToolbarFlexibleSpaceItem,layout",
        @"item shift-left: nil - view=nil subitems=0",
        @"item indent-group: NSToolbarItemGroup indent-group view=NSSegmentedControl subitems=2",
        @"item bold: nil - view=nil subitems=0",
        @"item layout: NSToolbarItem layout view=NSPopUpButton subitems=0",
        @"item strikethrough: NSToolbarItem strikethrough view=NSButton subitems=0",
        @"item nope: nil - view=nil subitems=0",
        @"layout popup items=3 pullsDown=1 actions=toggleEditorPane:,togglePreviewPane: frame={0,0,42,27}",
        @"group segments=3 style=2 tracking=2 id=text-formatting-group maxSize={111, 25} target=1 action=selectedToolbarItemGroupItem: width0=33",
        @"group subitems=bold,italic,underline action0=toggleStrong: target0=nil",
        @"strikethrough button frame={0,0,37,27} bezel=11 action=toggleStrikethrough: scaling=0",
        @"outlet document=nil",
        @"split ratio0=0.500000 thickness=1",
        @"split set 0.25 -> ratio=0.250000 a={0,0,250,100} b={251,0,750,100}",
        @"split set 0.5 -> ratio=0.500000 a={0,0,500,100} b={501,0,500,100}",
        @"split set -1 -> ratio=0.000000 a={0,0,0,100} b={1,0,1000,100}",
        @"split set 7 -> ratio=1.000000 a={0,0,1000,100} b={1001,0,0,100}",
        @"split set 0.333 -> ratio=0.333000 a={0,0,333,100} b={334,0,667,100}",
        @"split set 1 -> ratio=1.000000 a={0,0,1000,100} b={1001,0,0,100}",
        @"split set 0 -> ratio=0.000000 a={0,0,0,100} b={1,0,1000,100}",
        @"split swapped first=1 second=1 ratio=0.600000",
        @"split red color=1.0000,0.0000,0.0000,1.0000 identical=1",
        @"split equal red keeps first=1",
        @"split blue color=0.0000,0.0000,1.0000,1.0000",
        @"split nil color=0.0000,0.0000,0.0000,0.0980 same=1",
        @"editor initial scrollsPastEnd=0 contentRect={0,0,400,300} line=nil col=nil color=nil",
        @"editor set string sel={0, 0}",
        @"editor line2 col4 sel={9, 0}",
        @"editor place 1:1 sel={0, 0}",
        @"editor place 3:2 sel={19, 0}",
        @"editor place 2:1 sel={6, 0}",
        @"editor place 1:6 sel={5, 0}",
        @"editor place 4:1 sel={23, 0}",
        @"editor place 0:1 sel={23, 0}",
        @"editor place nil sel={0, 0}",
        @"editor place 2:nil sel={6, 0}",
        @"editor place nil:3 sel={2, 0}",
        @"editor scrollsPastEnd=1 contentRect(before runloop)={0,0,400,300}",
        @"editor contentRect(after runloop) width>0=1",
        @"editor off contentRect={0,0,400,300} frame={0,0,400,300}",
        @"editor highlight color=0.7500,0.7500,1.0000,1.0000",
        @"editor highlight color without selection color=nil",
        @"editor delegate=0",
        @"editor delegate after awakeFromNib=1 registered=1",
        @"editor overrides drawViewBackgroundInRect:=1",
    ];
    NSArray<NSString *> *actual = MPViewsBehaviourLines();
    XCTAssertEqual(actual.count, expected.count);
    for (NSUInteger i = 0; i < actual.count && i < expected.count; i++)
        XCTAssertEqualObjects(actual[i], expected[i]);
}

@end
