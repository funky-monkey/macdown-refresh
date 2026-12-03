//
//  MPSwiftPortUtilitiesTests.m
//  MacDownTests
//
//  Behaviour of the Swift ports of the utility classes (NSString+Lookup, MPUtilities, MPAsset, MPFileType,
//  MPHomebrewSubprocessController, MPMathJaxListener, NSUserDefaults+Suite, NSDocumentController+Document,
//  MPPlugIn, MPPlugInController; DOMNode+Text stays Objective-C and is only pinned). The expected values were produced by running the original
//  Objective-C implementations (a scratch program built from the sources at commit cbe2b69) on the very
//  same cases, which live in MPUtilitiesCases.inc and MPUtilitiesWebCases.inc. So these pin the old behaviour.
//

#import <XCTest/XCTest.h>
#import <WebKit/WebKit.h>
#import "MacDown-Swift.h"
#import "MPUtilities.h"
#import "MPAsset.h"
#import "MPHomebrewSubprocessController.h"
#import "DOMNode+Text.h"

static NSString *gTempDirectory;

static NSString *MPUTempDirectory(void)
{
    // Inside NSTemporaryDirectory(), so that documents created here stay out of "Open Recent".
    gTempDirectory = [NSTemporaryDirectory() stringByAppendingPathComponent:
                      [NSString stringWithFormat:@"mpu-test-%u", arc4random()]];
    [[NSFileManager defaultManager] createDirectoryAtPath:gTempDirectory withIntermediateDirectories:YES
                                               attributes:nil error:NULL];
    return gTempDirectory;
}

#include "MPUtilitiesCases.inc"
#include "MPUtilitiesWebCases.inc"

static NSDictionary<NSString *, NSString *> *MPUExpectedCases(void)
{
    return @{
    @"asset.MPAsset.0..0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.0..1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.0..2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.0.<b>.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.0.<b>.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.0.<b>.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.0.text/x-custom.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.0.text/x-custom.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.0.text/x-custom.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.1..0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.1..1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.1..2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.1.<b>.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.1.<b>.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.1.<b>.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.1.text/x-custom.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.1.text/x-custom.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.1.text/x-custom.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.2..0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.2..1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.2..2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.2.<b>.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.2.<b>.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.2.<b>.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.2.text/x-custom.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.2.text/x-custom.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.2.text/x-custom.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.3..0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.3..1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.3..2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.3.<b>.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.3.<b>.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.3.<b>.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.3.text/x-custom.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.3.text/x-custom.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.3.text/x-custom.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.4..0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.4..1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.4..2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.4.<b>.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.4.<b>.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.4.<b>.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.4.text/x-custom.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.4.text/x-custom.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.4.text/x-custom.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.5..0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.5..1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.5..2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.5.<b>.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.5.<b>.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.5.<b>.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.5.text/x-custom.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.5.text/x-custom.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.5.text/x-custom.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.6..0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.6..1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.6..2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.6.<b>.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.6.<b>.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.6.<b>.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.6.text/x-custom.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.6.text/x-custom.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.6.text/x-custom.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.7..0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.7..1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.7..2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.7.<b>.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.7.<b>.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.7.<b>.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.7.text/x-custom.0": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.7.text/x-custom.1": @"EXC NSInternalInconsistencyException",
    @"asset.MPAsset.7.text/x-custom.2": @"EXC NSInternalInconsistencyException",
    @"asset.MPEmbeddedScript.0..0": @"nil",
    @"asset.MPEmbeddedScript.0..1": @"<script type=\"text/javascript\">\nconsole.log('\u00e9');\n\n</script>",
    @"asset.MPEmbeddedScript.0..2": @"<script type=\"text/javascript\">\nconsole.log('\u00e9');\n\n</script>",
    @"asset.MPEmbeddedScript.0.<b>.0": @"nil",
    @"asset.MPEmbeddedScript.0.<b>.1": @"<script type=\"&lt;b&gt;\">\nconsole.log('\u00e9');\n\n</script>",
    @"asset.MPEmbeddedScript.0.<b>.2": @"<script type=\"&lt;b&gt;\">\nconsole.log('\u00e9');\n\n</script>",
    @"asset.MPEmbeddedScript.0.text/x-custom.0": @"nil",
    @"asset.MPEmbeddedScript.0.text/x-custom.1": @"<script type=\"text/x-custom\">\nconsole.log('\u00e9');\n\n</script>",
    @"asset.MPEmbeddedScript.0.text/x-custom.2": @"<script type=\"text/x-custom\">\nconsole.log('\u00e9');\n\n</script>",
    @"asset.MPEmbeddedScript.1..0": @"nil",
    @"asset.MPEmbeddedScript.1..1": @"<script type=\"text/javascript\">\na { b: \"c\" } /* <&> {{x}} */\n</script>",
    @"asset.MPEmbeddedScript.1..2": @"<script type=\"text/javascript\">\na { b: \"c\" } /* <&> {{x}} */\n</script>",
    @"asset.MPEmbeddedScript.1.<b>.0": @"nil",
    @"asset.MPEmbeddedScript.1.<b>.1": @"<script type=\"&lt;b&gt;\">\na { b: \"c\" } /* <&> {{x}} */\n</script>",
    @"asset.MPEmbeddedScript.1.<b>.2": @"<script type=\"&lt;b&gt;\">\na { b: \"c\" } /* <&> {{x}} */\n</script>",
    @"asset.MPEmbeddedScript.1.text/x-custom.0": @"nil",
    @"asset.MPEmbeddedScript.1.text/x-custom.1": @"<script type=\"text/x-custom\">\na { b: \"c\" } /* <&> {{x}} */\n</script>",
    @"asset.MPEmbeddedScript.1.text/x-custom.2": @"<script type=\"text/x-custom\">\na { b: \"c\" } /* <&> {{x}} */\n</script>",
    @"asset.MPEmbeddedScript.2..0": @"nil",
    @"asset.MPEmbeddedScript.2..1": @"<script type=\"text/javascript\">\nx\r\n</script>",
    @"asset.MPEmbeddedScript.2..2": @"<script type=\"text/javascript\">\nx\r\n</script>",
    @"asset.MPEmbeddedScript.2.<b>.0": @"nil",
    @"asset.MPEmbeddedScript.2.<b>.1": @"<script type=\"&lt;b&gt;\">\nx\r\n</script>",
    @"asset.MPEmbeddedScript.2.<b>.2": @"<script type=\"&lt;b&gt;\">\nx\r\n</script>",
    @"asset.MPEmbeddedScript.2.text/x-custom.0": @"nil",
    @"asset.MPEmbeddedScript.2.text/x-custom.1": @"<script type=\"text/x-custom\">\nx\r\n</script>",
    @"asset.MPEmbeddedScript.2.text/x-custom.2": @"<script type=\"text/x-custom\">\nx\r\n</script>",
    @"asset.MPEmbeddedScript.3..0": @"nil",
    @"asset.MPEmbeddedScript.3..1": @"<script type=\"text/javascript\">\n\n</script>",
    @"asset.MPEmbeddedScript.3..2": @"<script type=\"text/javascript\">\n\n</script>",
    @"asset.MPEmbeddedScript.3.<b>.0": @"nil",
    @"asset.MPEmbeddedScript.3.<b>.1": @"<script type=\"&lt;b&gt;\">\n\n</script>",
    @"asset.MPEmbeddedScript.3.<b>.2": @"<script type=\"&lt;b&gt;\">\n\n</script>",
    @"asset.MPEmbeddedScript.3.text/x-custom.0": @"nil",
    @"asset.MPEmbeddedScript.3.text/x-custom.1": @"<script type=\"text/x-custom\">\n\n</script>",
    @"asset.MPEmbeddedScript.3.text/x-custom.2": @"<script type=\"text/x-custom\">\n\n</script>",
    @"asset.MPEmbeddedScript.4..0": @"nil",
    @"asset.MPEmbeddedScript.4..1": @"<script type=\"text/javascript\">\n\n</script>",
    @"asset.MPEmbeddedScript.4..2": @"<script type=\"text/javascript\">\n\n</script>",
    @"asset.MPEmbeddedScript.4.<b>.0": @"nil",
    @"asset.MPEmbeddedScript.4.<b>.1": @"<script type=\"&lt;b&gt;\">\n\n</script>",
    @"asset.MPEmbeddedScript.4.<b>.2": @"<script type=\"&lt;b&gt;\">\n\n</script>",
    @"asset.MPEmbeddedScript.4.text/x-custom.0": @"nil",
    @"asset.MPEmbeddedScript.4.text/x-custom.1": @"<script type=\"text/x-custom\">\n\n</script>",
    @"asset.MPEmbeddedScript.4.text/x-custom.2": @"<script type=\"text/x-custom\">\n\n</script>",
    @"asset.MPEmbeddedScript.5..0": @"nil",
    @"asset.MPEmbeddedScript.5..1": @"<script type=\"text/javascript\" src=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\"></script>",
    @"asset.MPEmbeddedScript.5..2": @"<script type=\"text/javascript\" src=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\"></script>",
    @"asset.MPEmbeddedScript.5.<b>.0": @"nil",
    @"asset.MPEmbeddedScript.5.<b>.1": @"<script type=\"&lt;b&gt;\" src=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\"></script>",
    @"asset.MPEmbeddedScript.5.<b>.2": @"<script type=\"&lt;b&gt;\" src=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\"></script>",
    @"asset.MPEmbeddedScript.5.text/x-custom.0": @"nil",
    @"asset.MPEmbeddedScript.5.text/x-custom.1": @"<script type=\"text/x-custom\" src=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\"></script>",
    @"asset.MPEmbeddedScript.5.text/x-custom.2": @"<script type=\"text/x-custom\" src=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\"></script>",
    @"asset.MPEmbeddedScript.6..0": @"nil",
    @"asset.MPEmbeddedScript.6..1": @"<script type=\"text/javascript\" src=\"https://example.com/x.css\"></script>",
    @"asset.MPEmbeddedScript.6..2": @"<script type=\"text/javascript\" src=\"https://example.com/x.css\"></script>",
    @"asset.MPEmbeddedScript.6.<b>.0": @"nil",
    @"asset.MPEmbeddedScript.6.<b>.1": @"<script type=\"&lt;b&gt;\" src=\"https://example.com/x.css\"></script>",
    @"asset.MPEmbeddedScript.6.<b>.2": @"<script type=\"&lt;b&gt;\" src=\"https://example.com/x.css\"></script>",
    @"asset.MPEmbeddedScript.6.text/x-custom.0": @"nil",
    @"asset.MPEmbeddedScript.6.text/x-custom.1": @"<script type=\"text/x-custom\" src=\"https://example.com/x.css\"></script>",
    @"asset.MPEmbeddedScript.6.text/x-custom.2": @"<script type=\"text/x-custom\" src=\"https://example.com/x.css\"></script>",
    @"asset.MPEmbeddedScript.7..0": @"nil",
    @"asset.MPEmbeddedScript.7..1": @"<script type=\"text/javascript\" src=\"\"></script>",
    @"asset.MPEmbeddedScript.7..2": @"<script type=\"text/javascript\" src=\"\"></script>",
    @"asset.MPEmbeddedScript.7.<b>.0": @"nil",
    @"asset.MPEmbeddedScript.7.<b>.1": @"<script type=\"&lt;b&gt;\" src=\"\"></script>",
    @"asset.MPEmbeddedScript.7.<b>.2": @"<script type=\"&lt;b&gt;\" src=\"\"></script>",
    @"asset.MPEmbeddedScript.7.text/x-custom.0": @"nil",
    @"asset.MPEmbeddedScript.7.text/x-custom.1": @"<script type=\"text/x-custom\" src=\"\"></script>",
    @"asset.MPEmbeddedScript.7.text/x-custom.2": @"<script type=\"text/x-custom\" src=\"\"></script>",
    @"asset.MPScript.0..0": @"nil",
    @"asset.MPScript.0..1": @"<script type=\"text/javascript\">\nconsole.log('\u00e9');\n\n</script>",
    @"asset.MPScript.0..2": @"<script type=\"text/javascript\" src=\"file://<TMP>/a.js\"></script>",
    @"asset.MPScript.0.<b>.0": @"nil",
    @"asset.MPScript.0.<b>.1": @"<script type=\"&lt;b&gt;\">\nconsole.log('\u00e9');\n\n</script>",
    @"asset.MPScript.0.<b>.2": @"<script type=\"&lt;b&gt;\" src=\"file://<TMP>/a.js\"></script>",
    @"asset.MPScript.0.text/x-custom.0": @"nil",
    @"asset.MPScript.0.text/x-custom.1": @"<script type=\"text/x-custom\">\nconsole.log('\u00e9');\n\n</script>",
    @"asset.MPScript.0.text/x-custom.2": @"<script type=\"text/x-custom\" src=\"file://<TMP>/a.js\"></script>",
    @"asset.MPScript.1..0": @"nil",
    @"asset.MPScript.1..1": @"<script type=\"text/javascript\">\na { b: \"c\" } /* <&> {{x}} */\n</script>",
    @"asset.MPScript.1..2": @"<script type=\"text/javascript\" src=\"file://<TMP>/a.css\"></script>",
    @"asset.MPScript.1.<b>.0": @"nil",
    @"asset.MPScript.1.<b>.1": @"<script type=\"&lt;b&gt;\">\na { b: \"c\" } /* <&> {{x}} */\n</script>",
    @"asset.MPScript.1.<b>.2": @"<script type=\"&lt;b&gt;\" src=\"file://<TMP>/a.css\"></script>",
    @"asset.MPScript.1.text/x-custom.0": @"nil",
    @"asset.MPScript.1.text/x-custom.1": @"<script type=\"text/x-custom\">\na { b: \"c\" } /* <&> {{x}} */\n</script>",
    @"asset.MPScript.1.text/x-custom.2": @"<script type=\"text/x-custom\" src=\"file://<TMP>/a.css\"></script>",
    @"asset.MPScript.2..0": @"nil",
    @"asset.MPScript.2..1": @"<script type=\"text/javascript\">\nx\r\n</script>",
    @"asset.MPScript.2..2": @"<script type=\"text/javascript\" src=\"file://<TMP>/crlf.js\"></script>",
    @"asset.MPScript.2.<b>.0": @"nil",
    @"asset.MPScript.2.<b>.1": @"<script type=\"&lt;b&gt;\">\nx\r\n</script>",
    @"asset.MPScript.2.<b>.2": @"<script type=\"&lt;b&gt;\" src=\"file://<TMP>/crlf.js\"></script>",
    @"asset.MPScript.2.text/x-custom.0": @"nil",
    @"asset.MPScript.2.text/x-custom.1": @"<script type=\"text/x-custom\">\nx\r\n</script>",
    @"asset.MPScript.2.text/x-custom.2": @"<script type=\"text/x-custom\" src=\"file://<TMP>/crlf.js\"></script>",
    @"asset.MPScript.3..0": @"nil",
    @"asset.MPScript.3..1": @"<script type=\"text/javascript\">\n\n</script>",
    @"asset.MPScript.3..2": @"<script type=\"text/javascript\" src=\"file://<TMP>/empty.js\"></script>",
    @"asset.MPScript.3.<b>.0": @"nil",
    @"asset.MPScript.3.<b>.1": @"<script type=\"&lt;b&gt;\">\n\n</script>",
    @"asset.MPScript.3.<b>.2": @"<script type=\"&lt;b&gt;\" src=\"file://<TMP>/empty.js\"></script>",
    @"asset.MPScript.3.text/x-custom.0": @"nil",
    @"asset.MPScript.3.text/x-custom.1": @"<script type=\"text/x-custom\">\n\n</script>",
    @"asset.MPScript.3.text/x-custom.2": @"<script type=\"text/x-custom\" src=\"file://<TMP>/empty.js\"></script>",
    @"asset.MPScript.4..0": @"nil",
    @"asset.MPScript.4..1": @"<script type=\"text/javascript\">\n\n</script>",
    @"asset.MPScript.4..2": @"<script type=\"text/javascript\" src=\"file://<TMP>/missing.js\"></script>",
    @"asset.MPScript.4.<b>.0": @"nil",
    @"asset.MPScript.4.<b>.1": @"<script type=\"&lt;b&gt;\">\n\n</script>",
    @"asset.MPScript.4.<b>.2": @"<script type=\"&lt;b&gt;\" src=\"file://<TMP>/missing.js\"></script>",
    @"asset.MPScript.4.text/x-custom.0": @"nil",
    @"asset.MPScript.4.text/x-custom.1": @"<script type=\"text/x-custom\">\n\n</script>",
    @"asset.MPScript.4.text/x-custom.2": @"<script type=\"text/x-custom\" src=\"file://<TMP>/missing.js\"></script>",
    @"asset.MPScript.5..0": @"nil",
    @"asset.MPScript.5..1": @"<script type=\"text/javascript\" src=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\"></script>",
    @"asset.MPScript.5..2": @"<script type=\"text/javascript\" src=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\"></script>",
    @"asset.MPScript.5.<b>.0": @"nil",
    @"asset.MPScript.5.<b>.1": @"<script type=\"&lt;b&gt;\" src=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\"></script>",
    @"asset.MPScript.5.<b>.2": @"<script type=\"&lt;b&gt;\" src=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\"></script>",
    @"asset.MPScript.5.text/x-custom.0": @"nil",
    @"asset.MPScript.5.text/x-custom.1": @"<script type=\"text/x-custom\" src=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\"></script>",
    @"asset.MPScript.5.text/x-custom.2": @"<script type=\"text/x-custom\" src=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\"></script>",
    @"asset.MPScript.6..0": @"nil",
    @"asset.MPScript.6..1": @"<script type=\"text/javascript\" src=\"https://example.com/x.css\"></script>",
    @"asset.MPScript.6..2": @"<script type=\"text/javascript\" src=\"https://example.com/x.css\"></script>",
    @"asset.MPScript.6.<b>.0": @"nil",
    @"asset.MPScript.6.<b>.1": @"<script type=\"&lt;b&gt;\" src=\"https://example.com/x.css\"></script>",
    @"asset.MPScript.6.<b>.2": @"<script type=\"&lt;b&gt;\" src=\"https://example.com/x.css\"></script>",
    @"asset.MPScript.6.text/x-custom.0": @"nil",
    @"asset.MPScript.6.text/x-custom.1": @"<script type=\"text/x-custom\" src=\"https://example.com/x.css\"></script>",
    @"asset.MPScript.6.text/x-custom.2": @"<script type=\"text/x-custom\" src=\"https://example.com/x.css\"></script>",
    @"asset.MPScript.7..0": @"nil",
    @"asset.MPScript.7..1": @"<script type=\"text/javascript\" src=\"\"></script>",
    @"asset.MPScript.7..2": @"<script type=\"text/javascript\" src=\"\"></script>",
    @"asset.MPScript.7.<b>.0": @"nil",
    @"asset.MPScript.7.<b>.1": @"<script type=\"&lt;b&gt;\" src=\"\"></script>",
    @"asset.MPScript.7.<b>.2": @"<script type=\"&lt;b&gt;\" src=\"\"></script>",
    @"asset.MPScript.7.text/x-custom.0": @"nil",
    @"asset.MPScript.7.text/x-custom.1": @"<script type=\"text/x-custom\" src=\"\"></script>",
    @"asset.MPScript.7.text/x-custom.2": @"<script type=\"text/x-custom\" src=\"\"></script>",
    @"asset.MPStyleSheet.0..0": @"nil",
    @"asset.MPStyleSheet.0..1": @"<style type=\"text/css\">\nconsole.log('\u00e9');\n\n</style>",
    @"asset.MPStyleSheet.0..2": @"<link rel=\"stylesheet\" type=\"text/css\" href=\"file://<TMP>/a.js\">",
    @"asset.MPStyleSheet.0.<b>.0": @"nil",
    @"asset.MPStyleSheet.0.<b>.1": @"<style type=\"&lt;b&gt;\">\nconsole.log('\u00e9');\n\n</style>",
    @"asset.MPStyleSheet.0.<b>.2": @"<link rel=\"stylesheet\" type=\"&lt;b&gt;\" href=\"file://<TMP>/a.js\">",
    @"asset.MPStyleSheet.0.text/x-custom.0": @"nil",
    @"asset.MPStyleSheet.0.text/x-custom.1": @"<style type=\"text/x-custom\">\nconsole.log('\u00e9');\n\n</style>",
    @"asset.MPStyleSheet.0.text/x-custom.2": @"<link rel=\"stylesheet\" type=\"text/x-custom\" href=\"file://<TMP>/a.js\">",
    @"asset.MPStyleSheet.1..0": @"nil",
    @"asset.MPStyleSheet.1..1": @"<style type=\"text/css\">\na { b: \"c\" } /* <&> {{x}} */\n</style>",
    @"asset.MPStyleSheet.1..2": @"<link rel=\"stylesheet\" type=\"text/css\" href=\"file://<TMP>/a.css\">",
    @"asset.MPStyleSheet.1.<b>.0": @"nil",
    @"asset.MPStyleSheet.1.<b>.1": @"<style type=\"&lt;b&gt;\">\na { b: \"c\" } /* <&> {{x}} */\n</style>",
    @"asset.MPStyleSheet.1.<b>.2": @"<link rel=\"stylesheet\" type=\"&lt;b&gt;\" href=\"file://<TMP>/a.css\">",
    @"asset.MPStyleSheet.1.text/x-custom.0": @"nil",
    @"asset.MPStyleSheet.1.text/x-custom.1": @"<style type=\"text/x-custom\">\na { b: \"c\" } /* <&> {{x}} */\n</style>",
    @"asset.MPStyleSheet.1.text/x-custom.2": @"<link rel=\"stylesheet\" type=\"text/x-custom\" href=\"file://<TMP>/a.css\">",
    @"asset.MPStyleSheet.2..0": @"nil",
    @"asset.MPStyleSheet.2..1": @"<style type=\"text/css\">\nx\r\n</style>",
    @"asset.MPStyleSheet.2..2": @"<link rel=\"stylesheet\" type=\"text/css\" href=\"file://<TMP>/crlf.js\">",
    @"asset.MPStyleSheet.2.<b>.0": @"nil",
    @"asset.MPStyleSheet.2.<b>.1": @"<style type=\"&lt;b&gt;\">\nx\r\n</style>",
    @"asset.MPStyleSheet.2.<b>.2": @"<link rel=\"stylesheet\" type=\"&lt;b&gt;\" href=\"file://<TMP>/crlf.js\">",
    @"asset.MPStyleSheet.2.text/x-custom.0": @"nil",
    @"asset.MPStyleSheet.2.text/x-custom.1": @"<style type=\"text/x-custom\">\nx\r\n</style>",
    @"asset.MPStyleSheet.2.text/x-custom.2": @"<link rel=\"stylesheet\" type=\"text/x-custom\" href=\"file://<TMP>/crlf.js\">",
    @"asset.MPStyleSheet.3..0": @"nil",
    @"asset.MPStyleSheet.3..1": @"<style type=\"text/css\">\n\n</style>",
    @"asset.MPStyleSheet.3..2": @"<link rel=\"stylesheet\" type=\"text/css\" href=\"file://<TMP>/empty.js\">",
    @"asset.MPStyleSheet.3.<b>.0": @"nil",
    @"asset.MPStyleSheet.3.<b>.1": @"<style type=\"&lt;b&gt;\">\n\n</style>",
    @"asset.MPStyleSheet.3.<b>.2": @"<link rel=\"stylesheet\" type=\"&lt;b&gt;\" href=\"file://<TMP>/empty.js\">",
    @"asset.MPStyleSheet.3.text/x-custom.0": @"nil",
    @"asset.MPStyleSheet.3.text/x-custom.1": @"<style type=\"text/x-custom\">\n\n</style>",
    @"asset.MPStyleSheet.3.text/x-custom.2": @"<link rel=\"stylesheet\" type=\"text/x-custom\" href=\"file://<TMP>/empty.js\">",
    @"asset.MPStyleSheet.4..0": @"nil",
    @"asset.MPStyleSheet.4..1": @"<style type=\"text/css\">\n\n</style>",
    @"asset.MPStyleSheet.4..2": @"<link rel=\"stylesheet\" type=\"text/css\" href=\"file://<TMP>/missing.js\">",
    @"asset.MPStyleSheet.4.<b>.0": @"nil",
    @"asset.MPStyleSheet.4.<b>.1": @"<style type=\"&lt;b&gt;\">\n\n</style>",
    @"asset.MPStyleSheet.4.<b>.2": @"<link rel=\"stylesheet\" type=\"&lt;b&gt;\" href=\"file://<TMP>/missing.js\">",
    @"asset.MPStyleSheet.4.text/x-custom.0": @"nil",
    @"asset.MPStyleSheet.4.text/x-custom.1": @"<style type=\"text/x-custom\">\n\n</style>",
    @"asset.MPStyleSheet.4.text/x-custom.2": @"<link rel=\"stylesheet\" type=\"text/x-custom\" href=\"file://<TMP>/missing.js\">",
    @"asset.MPStyleSheet.5..0": @"nil",
    @"asset.MPStyleSheet.5..1": @"<link rel=\"stylesheet\" type=\"text/css\" href=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\">",
    @"asset.MPStyleSheet.5..2": @"<link rel=\"stylesheet\" type=\"text/css\" href=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\">",
    @"asset.MPStyleSheet.5.<b>.0": @"nil",
    @"asset.MPStyleSheet.5.<b>.1": @"<link rel=\"stylesheet\" type=\"&lt;b&gt;\" href=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\">",
    @"asset.MPStyleSheet.5.<b>.2": @"<link rel=\"stylesheet\" type=\"&lt;b&gt;\" href=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\">",
    @"asset.MPStyleSheet.5.text/x-custom.0": @"nil",
    @"asset.MPStyleSheet.5.text/x-custom.1": @"<link rel=\"stylesheet\" type=\"text/x-custom\" href=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\">",
    @"asset.MPStyleSheet.5.text/x-custom.2": @"<link rel=\"stylesheet\" type=\"text/x-custom\" href=\"http://example.com/a%20b.js?x=1&amp;y=%3C2%3E\">",
    @"asset.MPStyleSheet.6..0": @"nil",
    @"asset.MPStyleSheet.6..1": @"<link rel=\"stylesheet\" type=\"text/css\" href=\"https://example.com/x.css\">",
    @"asset.MPStyleSheet.6..2": @"<link rel=\"stylesheet\" type=\"text/css\" href=\"https://example.com/x.css\">",
    @"asset.MPStyleSheet.6.<b>.0": @"nil",
    @"asset.MPStyleSheet.6.<b>.1": @"<link rel=\"stylesheet\" type=\"&lt;b&gt;\" href=\"https://example.com/x.css\">",
    @"asset.MPStyleSheet.6.<b>.2": @"<link rel=\"stylesheet\" type=\"&lt;b&gt;\" href=\"https://example.com/x.css\">",
    @"asset.MPStyleSheet.6.text/x-custom.0": @"nil",
    @"asset.MPStyleSheet.6.text/x-custom.1": @"<link rel=\"stylesheet\" type=\"text/x-custom\" href=\"https://example.com/x.css\">",
    @"asset.MPStyleSheet.6.text/x-custom.2": @"<link rel=\"stylesheet\" type=\"text/x-custom\" href=\"https://example.com/x.css\">",
    @"asset.MPStyleSheet.7..0": @"nil",
    @"asset.MPStyleSheet.7..1": @"<link rel=\"stylesheet\" type=\"text/css\" href=\"\">",
    @"asset.MPStyleSheet.7..2": @"<link rel=\"stylesheet\" type=\"text/css\" href=\"\">",
    @"asset.MPStyleSheet.7.<b>.0": @"nil",
    @"asset.MPStyleSheet.7.<b>.1": @"<link rel=\"stylesheet\" type=\"&lt;b&gt;\" href=\"\">",
    @"asset.MPStyleSheet.7.<b>.2": @"<link rel=\"stylesheet\" type=\"&lt;b&gt;\" href=\"\">",
    @"asset.MPStyleSheet.7.text/x-custom.0": @"nil",
    @"asset.MPStyleSheet.7.text/x-custom.1": @"<link rel=\"stylesheet\" type=\"text/x-custom\" href=\"\">",
    @"asset.MPStyleSheet.7.text/x-custom.2": @"<link rel=\"stylesheet\" type=\"text/x-custom\" href=\"\">",
    @"asset.classes": @"MPStyleSheet MPScript MPEmbeddedScript MPEmbeddedScript",
    @"asset.constants": @"text/css text/javascript text/x-mathjax-config",
    @"asset.enum": @"0 1 2",
    @"asset.noargs": @"<link rel=\"stylesheet\" type=\"text/css\" href=\"\"> <script type=\"text/javascript\" src=\"\"></script> -",
    @"filetype.enum": @"0 1 2 3",
    @"filetype.extension": @"00001112223333 3",
    @"filetype.names": @"md/Markdown/1 rmd/RMarkdown/1 tex/LaTeX/1 txt/Text/0 txt/Text/0 txt/Text/0 ",
    @"filetype.uti": @"0120333 3",
    @"front.0": @"30 M13MutableOrderedDictionary({\n\ttitle = Hi;\n\ttags =     (\n        a,\n        b\n    )\n})",
    @"front.1": @"14 M13MutableOrderedDictionary({\n\tk = v\n})",
    @"front.10": @"12 M13MutableOrderedDictionary({\n\ta = b\n})",
    @"front.11": @"18 M13MutableOrderedDictionary({\n\ttitle = \u00e9\U0001f600\n})",
    @"front.12": @"0 nil",
    @"front.2": @"0 nil",
    @"front.3": @"0 nil",
    @"front.4": @"0 nil",
    @"front.5": @"0 nil",
    @"front.6": @"15 ['a','b']",
    @"front.7": @"52 M13MutableOrderedDictionary({\n\tkey = 1;\n\tn = 2.5;\n\tb = true;\n\tnull = ~;\n\tnested =     {\t\na = b\n\t}\n})",
    @"front.8": @"0 nil",
    @"front.9": @"0 nil",
    @"front.null.0": @"M13MutableOrderedDictionary({\n\ttitle = Hi;\n\ttags =     (\n        a,\n        b\n    )\n})",
    @"front.null.1": @"M13MutableOrderedDictionary({\n\tk = v\n})",
    @"front.null.10": @"M13MutableOrderedDictionary({\n\ta = b\n})",
    @"front.null.11": @"M13MutableOrderedDictionary({\n\ttitle = \u00e9\U0001f600\n})",
    @"front.null.12": @"nil",
    @"front.null.2": @"nil",
    @"front.null.3": @"nil",
    @"front.null.4": @"nil",
    @"front.null.5": @"nil",
    @"front.null.6": @"['a','b']",
    @"front.null.7": @"M13MutableOrderedDictionary({\n\tkey = 1;\n\tn = 2.5;\n\tb = true;\n\tnull = ~;\n\tnested =     {\t\na = b\n\t}\n})",
    @"front.null.8": @"nil",
    @"front.null.9": @"nil",
    @"hasExt..": @"1",
    @"hasExt..md.md": @"0",
    @"hasExt.a.": @"1",
    @"hasExt.a..": @"1",
    @"hasExt.a.MD.md": @"0",
    @"hasExt.a.md.md": @"1",
    @"hasExt.a.tar.gz.gz": @"1",
    @"hasExt.dir/a.markdown.markdown": @"1",
    @"hasExt.x.md/.md": @"1",
    @"lookup.0.0": @"-1 0 0",
    @"lookup.0.1": @"-1 0 0",
    @"lookup.0.2": @"-1 0 0",
    @"lookup.1.0": @"-1 3 0",
    @"lookup.1.1": @"-1 3 0",
    @"lookup.1.2": @"-1 3 0",
    @"lookup.1.3": @"-1 3 0",
    @"lookup.1.4": @"-1 3 0",
    @"lookup.1.5": @"-1 3 0",
    @"lookup.10.0": @"-1 1 0",
    @"lookup.10.1": @"-1 5 0",
    @"lookup.10.2": @"1 5 2",
    @"lookup.10.3": @"1 5 3",
    @"lookup.10.4": @"1 5 4",
    @"lookup.10.5": @"1 5 5",
    @"lookup.10.6": @"1 5 5",
    @"lookup.10.7": @"1 5 5",
    @"lookup.2.0": @"-1 3 0",
    @"lookup.2.1": @"-1 3 0",
    @"lookup.2.2": @"-1 3 0",
    @"lookup.2.3": @"-1 7 0",
    @"lookup.2.4": @"3 7 4",
    @"lookup.2.5": @"3 7 4",
    @"lookup.2.6": @"3 7 4",
    @"lookup.2.7": @"3 7 4",
    @"lookup.2.8": @"3 7 4",
    @"lookup.2.9": @"3 7 4",
    @"lookup.3.0": @"-1 1 0",
    @"lookup.3.1": @"0 1 1",
    @"lookup.3.2": @"0 1 1",
    @"lookup.3.3": @"0 1 1",
    @"lookup.4.0": @"-1 1 0",
    @"lookup.4.1": @"-1 1 0",
    @"lookup.4.2": @"-1 4 0",
    @"lookup.4.3": @"2 4 3",
    @"lookup.4.4": @"2 4 3",
    @"lookup.4.5": @"2 6 3",
    @"lookup.4.6": @"5 6 6",
    @"lookup.4.7": @"5 6 6",
    @"lookup.4.8": @"5 6 6",
    @"lookup.5.0": @"-1 5 0",
    @"lookup.5.1": @"-1 5 1",
    @"lookup.5.10": @"5 10 7",
    @"lookup.5.11": @"5 10 7",
    @"lookup.5.12": @"5 10 7",
    @"lookup.5.2": @"-1 5 2",
    @"lookup.5.3": @"-1 5 3",
    @"lookup.5.4": @"-1 5 4",
    @"lookup.5.5": @"-1 10 4",
    @"lookup.5.6": @"5 10 6",
    @"lookup.5.7": @"5 10 7",
    @"lookup.5.8": @"5 10 7",
    @"lookup.5.9": @"5 10 7",
    @"lookup.6.0": @"-1 5 0",
    @"lookup.6.1": @"-1 5 0",
    @"lookup.6.10": @"5 11 6",
    @"lookup.6.11": @"5 12 6",
    @"lookup.6.12": @"11 20 12",
    @"lookup.6.13": @"12 20 13",
    @"lookup.6.14": @"12 20 14",
    @"lookup.6.15": @"12 20 15",
    @"lookup.6.16": @"12 20 15",
    @"lookup.6.17": @"12 20 15",
    @"lookup.6.18": @"12 20 15",
    @"lookup.6.19": @"12 20 15",
    @"lookup.6.2": @"-1 5 0",
    @"lookup.6.20": @"12 20 15",
    @"lookup.6.21": @"12 20 15",
    @"lookup.6.22": @"12 20 15",
    @"lookup.6.3": @"-1 5 0",
    @"lookup.6.4": @"-1 5 0",
    @"lookup.6.5": @"-1 11 0",
    @"lookup.6.6": @"5 11 6",
    @"lookup.6.7": @"5 11 6",
    @"lookup.6.8": @"5 11 6",
    @"lookup.6.9": @"5 11 6",
    @"lookup.7.0": @"-1 4 0",
    @"lookup.7.1": @"-1 4 0",
    @"lookup.7.2": @"-1 4 0",
    @"lookup.7.3": @"-1 4 0",
    @"lookup.7.4": @"-1 6 0",
    @"lookup.7.5": @"4 6 5",
    @"lookup.7.6": @"4 6 5",
    @"lookup.7.7": @"4 6 5",
    @"lookup.7.8": @"4 6 5",
    @"lookup.8.0": @"-1 2 0",
    @"lookup.8.1": @"0 2 1",
    @"lookup.8.2": @"0 5 1",
    @"lookup.8.3": @"2 5 3",
    @"lookup.8.4": @"2 5 4",
    @"lookup.8.5": @"2 5 4",
    @"lookup.8.6": @"2 5 4",
    @"lookup.8.7": @"2 5 4",
    @"lookup.9.0": @"-1 3 0",
    @"lookup.9.1": @"-1 3 1",
    @"lookup.9.2": @"-1 3 2",
    @"lookup.9.3": @"-1 3 3",
    @"lookup.9.4": @"-1 3 3",
    @"lookup.9.5": @"-1 3 3",
    @"lookup.max": @"2 2 3",
    @"matches.(.": @"nil",
    @"matches.(.ab\n\n  \nab": @"nil",
    @"matches.(.abc 12 de\n3": @"nil",
    @"matches.(.\u00e9a1": @"nil",
    @"matches.(a)(b)?.": @"",
    @"matches.(a)(b)?.ab\n\n  \nab": @"{0, 2}/3 {7, 2}/3",
    @"matches.(a)(b)?.abc 12 de\n3": @"{0, 2}/3",
    @"matches.(a)(b)?.\u00e9a1": @"{1, 1}/3",
    @"matches..": @"nil",
    @"matches..ab\n\n  \nab": @"nil",
    @"matches..abc 12 de\n3": @"nil",
    @"matches..\u00e9a1": @"nil",
    @"matches.[a-z]+.": @"",
    @"matches.[a-z]+.ab\n\n  \nab": @"{0, 2}/1 {7, 2}/1",
    @"matches.[a-z]+.abc 12 de\n3": @"{0, 3}/1 {7, 2}/1",
    @"matches.[a-z]+.\u00e9a1": @"{1, 1}/1",
    @"matches.\\d.": @"",
    @"matches.\\d.ab\n\n  \nab": @"",
    @"matches.\\d.abc 12 de\n3": @"{4, 1}/1 {5, 1}/1 {10, 1}/1",
    @"matches.\\d.\u00e9a1": @"{2, 1}/1",
    @"matches.\\n.": @"",
    @"matches.\\n.ab\n\n  \nab": @"{2, 1}/1 {3, 1}/1 {6, 1}/1",
    @"matches.\\n.abc 12 de\n3": @"{9, 1}/1",
    @"matches.\\n.\u00e9a1": @"",
    @"matches.^\\s*$.": @"{0, 0}/1",
    @"matches.^\\s*$.ab\n\n  \nab": @"",
    @"matches.^\\s*$.abc 12 de\n3": @"",
    @"matches.^\\s*$.\u00e9a1": @"",
    @"mathjax.hits": @"112",
    @"mathjax.keys": @"01011011",
    @"mathjax.raw": @"__NSDictionaryM ['a','b']",
    @"mathjax.rawAfterInvoke": @"{}",
    @"mathjax.rawBefore": @"nil",
    @"mathjax.selectors": @"0111",
    @"suite.array": @"[num(1),'a',{x:num(1)}]",
    @"suite.init": @"'v\u00e9'",
    @"suite.init.class": @"NSUserDefaults",
    @"suite.initial": @"nil",
    @"suite.number": @"num(42)",
    @"suite.removed": @"nil",
    @"suite.standard.untouched": @"num(42)",
    @"suite.string": @"'v\u00e9'",
    @"title.0": @"'One'",
    @"title.1": @"'One'",
    @"title.10": @"'Tab title'",
    @"title.11": @"'a'",
    @"title.12": @"nil",
    @"title.13": @"'B'",
    @"title.2": @"'Three'",
    @"title.3": @"'Four'",
    @"title.4": @"'Six'",
    @"title.5": @"nil",
    @"title.6": @"nil",
    @"title.7": @"nil",
    @"title.8": @"nil",
    @"title.9": @"'padded  '",
    @"util.dataDirectory.empty": @"<ROOT>",
    @"util.dataDirectory.nil": @"<ROOT>",
    @"util.dataDirectory.slash": @"<ROOT>/x",
    @"util.dataDirectory.sub": @"<ROOT>/a/b",
    @"util.dataMap.missing": @"nil",
    @"util.isNewline": @"00111100100001100000",
    @"util.isWhitespace": @"01000010011110011000",
    @"util.js.arr": @"[num(0),<null>,{},'x',num(1.5),num(1)]",
    @"util.js.big": @"[num(1),num(2),num(3),num(4),num(5),num(6),num(7),num(8),num(9),num(10),num(11),num(12),num(13),num(14),num(15),num(16),num(17),num(18),num(19),num(20)]",
    @"util.js.cyclic": @"nil",
    @"util.js.d": @"nil",
    @"util.js.empty": @"nil",
    @"util.js.n": @"nil",
    @"util.js.nilcode": @"nil",
    @"util.js.num": @"nil",
    @"util.js.o2": @"nil",
    @"util.js.obj": @"{baz:num(42),deep:{a:[num(1),num(2),{b:<null>}]},foo:'bar'}",
    @"util.js.s": @"nil",
    @"util.js.str": @"nil",
    @"util.js.syntax": @"nil",
    @"util.js.throws": @"nil",
    @"util.js.w": @"nil",
    @"util.list.custom": @"['A.PLUGIN','C.PLUGIN','D.E.PLUGIN','DIR.PLUGIN']",
    @"util.list.empty": @"[]",
    @"util.list.missing": @"[]",
    @"util.list.nilext": @"[]",
    @"util.list.nilprocessor": @"['<TMP>/list/a.plugin','<TMP>/list/b.txt','<TMP>/list/c.PLUGIN','<TMP>/list/d.e.plugin','<TMP>/list/dir.plugin']",
    @"util.list.plugin": @"['a','d.e','dir']",
    @"util.list.txt": @"['b']",
    @"util.pathToDataFile": @"<ROOT>/d/n.css",
    @"util.pathToDataFile.nildir": @"<ROOT>/n.css",
    @"util.processor.direct": @"'a' nil nil",
    @"util.read.<TMP>": @"0 ",
    @"util.read.<TMP>/missing": @"0 ",
    @"util.read.<TMP>/read-bad.txt": @"0 ",
    @"util.read.<TMP>/read-bom.txt": @"2 hi",
    @"util.read.<TMP>/read-empty.txt": @"0 ",
    @"util.read.<TMP>/read-good.txt": @"8 h\u00e9llo\n\U0001f600",
    @"util.read.<TMP>/read-utf16.txt": @"0 ",
    @"util.stringIsNewline": @"110001100",
    @"util.stylePath.a b": @"<ROOT>/Styles/a b.css",
    @"util.stylePath.a.b": @"<ROOT>/Styles/a.b.css",
    @"util.stylePath.a.style": @"<ROOT>/Styles/a.style.css",
    @"util.stylePath.dir/x": @"<ROOT>/Styles/dir/x.css",
    @"util.stylePath.\u00e9.css": @"<ROOT>/Styles/\u00e9.css",
    @"util.stylePath.foo": @"<ROOT>/Styles/foo.css",
    @"util.stylePath.foo.CSS": @"<ROOT>/Styles/foo.CSS.css",
    @"util.stylePath.foo.css": @"<ROOT>/Styles/foo.css",
    @"util.stylePath.nil": @"nil",
    @"util.themePath.a b": @"<ROOT>/Themes/a b.style",
    @"util.themePath.a.b": @"<ROOT>/Themes/a.b.style",
    @"util.themePath.a.style": @"<ROOT>/Themes/a.style",
    @"util.themePath.dir/x": @"<ROOT>/Themes/dir/x.style",
    @"util.themePath.\u00e9.css": @"<ROOT>/Themes/\u00e9.css.style",
    @"util.themePath.foo": @"<ROOT>/Themes/foo.style",
    @"util.themePath.foo.CSS": @"<ROOT>/Themes/foo.CSS.style",
    @"util.themePath.foo.css": @"<ROOT>/Themes/foo.css.style",
    };
}

static NSDictionary<NSString *, NSString *> *MPUExpectedWebCases(void)
{
    return @{
    @"dom.0": @"loaded=1 doc=8 61 50 body=8 61 50 html=8 61 50 text=2 9 8 fragment=0 0 0",
    @"dom.1": @"loaded=1 doc=0 0 0 body=0 0 0 html=0 0 0 text=2 9 8 fragment=0 0 0",
    @"dom.10": @"loaded=1 doc=4 17 15 body=4 17 15 html=4 17 15 text=2 9 8 fragment=0 0 0",
    @"dom.11": @"loaded=1 doc=3 12 11 body=3 12 11 html=3 12 11 text=2 9 8 fragment=0 0 0",
    @"dom.2": @"loaded=1 doc=0 0 0 body=0 0 0 html=0 0 0 text=2 9 8 fragment=0 0 0",
    @"dom.3": @"loaded=1 doc=4 15 15 body=4 15 15 html=4 15 15 text=2 9 8 fragment=0 0 0",
    @"dom.4": @"loaded=1 doc=7 41 35 body=7 41 35 html=7 41 35 text=2 9 8 fragment=0 0 0",
    @"dom.5": @"loaded=1 doc=3 22 14 body=3 22 14 html=3 22 14 text=2 9 8 fragment=0 0 0",
    @"dom.6": @"loaded=1 doc=2 8 6 body=2 8 6 html=2 8 6 text=2 9 8 fragment=0 0 0",
    @"dom.7": @"loaded=1 doc=1 10 8 body=1 10 8 html=1 10 8 text=2 9 8 fragment=0 0 0",
    @"dom.8": @"loaded=1 doc=4 10 9 body=4 10 9 html=4 10 9 text=2 9 8 fragment=0 0 0",
    @"dom.9": @"loaded=1 doc=5 12 10 body=5 12 10 html=5 12 10 text=2 9 8 fragment=0 0 0",
    @"homebrew.noargs": @"immediate[calls=1 arg=nil] later[calls=1 arg=nil]",
    @"homebrew.prefix": @"immediate[calls=1 arg=nil] later[calls=1 arg=nil]",
    @"plugin.bare": @"plugin=1 name=My Bare runYes=0 runNo=0 log=",
    @"plugin.bare.run": @"0",
    @"plugin.full": @"plugin=1 name=Full \u00e9 runYes=1 runNo=0 log=init,run:yes,run:no",
    @"plugin.fullNotLoaded": @"plugin=1 name=Full \u00e9 runYes=1 runNo=0 log=load,init,run:yes,run:no",
    @"plugin.loadFails": @"plugin=0 name=(null) runYes=0 runNo=0 log=load",
    @"plugin.nilBundle": @"0",
    @"plugin.nilName": @"plugin=1 name=Nil.name runYes=0 runNo=0 log=",
    @"plugin.noPrincipal": @"plugin=0 name=(null) runYes=0 runNo=0 log=",
    };
}


@interface MPSwiftPortUtilitiesTests : XCTestCase
@end


@implementation MPSwiftPortUtilitiesTests

- (void)tearDown
{
    if (gTempDirectory)
        [[NSFileManager defaultManager] removeItemAtPath:gTempDirectory error:NULL];
    gTempDirectory = nil;
    [super tearDown];
}

- (void)assertCases:(NSDictionary<NSString *, NSString *> *)actual
           expected:(NSDictionary<NSString *, NSString *> *)expected
{
    XCTAssertEqual(actual.count, expected.count);
    for (NSString *key in expected)
        XCTAssertEqualObjects(actual[key], expected[key], @"%@", key);
}

#pragma mark - Oracle cases

// NSString+Lookup, MPUtilities, MPFileType, MPAsset, NSUserDefaults+Suite, MPMathJaxListener.
- (void)testSwiftPortsMatchObjectiveCOracle
{
    [self assertCases:MPUtilitiesCases() expected:MPUExpectedCases()];
}

// DOMNode+Text (not ported, pinned), MPHomebrewSubprocessController, MPPlugIn.
- (void)testWebAndSubprocessPortsMatchObjectiveCOracle
{
    NSMutableDictionary *actual = [MPUtilitiesWebCases() mutableCopy];
    [actual addEntriesFromDictionary:MPUtilitiesPlugInCases()];
    [self assertCases:actual expected:MPUExpectedWebCases()];
}

#pragma mark - Cases the oracle cannot run

- (void)testHighlightingThemeURL
{
    // Needs the app bundle's Prism themes, which the scratch program did not have. Logic read from the original.
    XCTAssertEqualObjects(MPHighlightingThemeURLForName(@"Tomorrow").lastPathComponent, @"prism-tomorrow.css");
    XCTAssertEqualObjects(MPHighlightingThemeURLForName(@"tomorrow.css").lastPathComponent, @"prism-tomorrow.css");
    XCTAssertEqualObjects(MPHighlightingThemeURLForName(@"No Such Theme").lastPathComponent, @"prism.css");
    XCTAssertEqualObjects(MPHighlightingThemeURLForName(nil).lastPathComponent, @"prism.css");
}

- (void)testGetDataMap
{
    NSDictionary *map = MPGetDataMap(@"data");
    XCTAssertTrue([map isKindOfClass:[NSDictionary class]]);
    XCTAssertGreaterThan(map.count, 0u);
}

- (void)testUndefinedJavaScriptVariable
{
    // The Objective-C version crashed here; the port returns nil.
    XCTAssertNil(MPGetObjectFromJavaScript(@"var a = 1;", @"missing"));
    XCTAssertNil(MPGetObjectFromJavaScript(@"var f = function () {};", @"f"));
}

- (void)testStyleAndThemeNamesUseTheDataDirectory
{
    NSString *root = MPDataDirectory(nil);
    XCTAssertEqualObjects(root.lastPathComponent, [NSBundle mainBundle].infoDictionary[@"CFBundleName"]);
    XCTAssertEqualObjects(root.stringByDeletingLastPathComponent,
                          NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES)[0]);
    XCTAssertEqualObjects(MPStylePathForName(@"x"), [root stringByAppendingPathComponent:@"Styles/x.css"]);
    XCTAssertEqualObjects(MPThemePathForName(@"x"), [root stringByAppendingPathComponent:@"Themes/x.style"]);
    XCTAssertEqualObjects(MPPathToDataFile(@"n", @"d"), [root stringByAppendingPathComponent:@"d/n"]);
}

- (void)testDirectoryConstants
{
    XCTAssertEqualObjects(kMPPlugInsDirectoryName, @"PlugIns");
    XCTAssertEqualObjects(kMPPlugInFileExtension, @"plugin");
    XCTAssertEqualObjects(kMPStylesDirectoryName, @"Styles");
    XCTAssertEqualObjects(kMPStyleFileExtension, @"css");
    XCTAssertEqualObjects(kMPThemesDirectoryName, @"Themes");
    XCTAssertEqualObjects(kMPThemeFileExtension, @"style");
}

- (void)testDocumentOpenCompletionEmptyBlockIsCallable
{
    MPDocumentOpenCompletionEmpty(nil, NO, nil);
}

#pragma mark - NSDocumentController+Document

- (void)testRecentDocumentFilter
{
    NSDocumentController *c = [NSDocumentController sharedDocumentController];
    NSString *tmp = MPUTempDirectory();
    NSString *file = [tmp stringByAppendingPathComponent:@"recent.md"];
    [@"x" writeToFile:file atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    NSURL *url = [NSURL fileURLWithPath:file];

    [c mp_noteNewRecentDocumentURL:nil];
    [c mp_noteNewRecentDocumentURL:[NSURL URLWithString:@"http://example.com/a.md"]];
    [c mp_noteNewRecentDocumentURL:url];    // inside the temporary directory: filtered out
    MPUSpin(^BOOL{ return NO; }, 0.3);
    XCTAssertFalse([c.recentDocumentURLs containsObject:url]);
    XCTAssertFalse([c.recentDocumentURLs containsObject:[NSURL URLWithString:@"http://example.com/a.md"]]);
}

- (void)testCreateNewEmptyDocument
{
    NSDocumentController *c = [NSDocumentController sharedDocumentController];
    NSString *tmp = MPUTempDirectory();
    NSURL *url = [NSURL fileURLWithPath:[tmp stringByAppendingPathComponent:@"new.md"]];

    NSError *error = nil;
    NSDocument *doc = [c createNewEmptyDocumentForURL:url display:NO error:&error];
    XCTAssertNotNil(doc, @"%@", error);
    XCTAssertNil(error);
    XCTAssertTrue([[NSFileManager defaultManager] fileExistsAtPath:url.path]);
    XCTAssertEqual([NSData dataWithContentsOfURL:url].length, 0u);
    XCTAssertTrue(doc.draft);
    XCTAssertEqualObjects(doc.fileURL, url);
    [doc close];
}

#pragma mark - MPPlugInController

- (void)testPlugInMenuIsRebuiltFromThePlugInsDirectory
{
    MPPlugInController *controller = [[MPPlugInController alloc] init];
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"PlugIns"];
    [menu addItemWithTitle:@"stale" action:NULL keyEquivalent:@""];

    NSUInteger expected = 0;
    for (NSString *path in MPListEntriesForDirectory(kMPPlugInsDirectoryName, nil))
        if ([path.pathExtension isEqualToString:kMPPlugInFileExtension])
            expected++;
    [controller menuNeedsUpdate:menu];
    XCTAssertLessThanOrEqual(menu.numberOfItems, (NSInteger)expected);   // not every bundle loads
    for (NSMenuItem *item in menu.itemArray)
    {
        XCTAssertEqualObjects(item.title, [(MPPlugIn *)item.representedObject name]);
        XCTAssertEqual(item.target, controller);
        XCTAssertEqual(item.action, NSSelectorFromString(@"invokePlugIn:"));
    }
    XCTAssertNil(controller.documentController);
    XCTAssertTrue([controller conformsToProtocol:@protocol(NSMenuDelegate)]);
}

@end
