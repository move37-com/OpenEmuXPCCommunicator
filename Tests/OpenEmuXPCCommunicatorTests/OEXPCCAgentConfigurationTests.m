#import <XCTest/XCTest.h>
#import "OEXPCCAgent.h"
#import "OEXPCCAgentConfiguration.h"
#import "OEXPCCAgentConfiguration_Internal.h"

@interface OEXPCCAgentConfigurationTests : XCTestCase
@end

@implementation OEXPCCAgentConfigurationTests

- (void)testAgentIsFoundInTheApplicationsHelpers
{
    NSFileManager *files = [NSFileManager defaultManager];
    NSURL *app = [[files temporaryDirectory] URLByAppendingPathComponent:[[[NSUUID UUID] UUIDString] stringByAppendingPathExtension:@"app"]];
    NSURL *helpers = [app URLByAppendingPathComponent:@"Contents/Helpers"];
    NSURL *agent = [helpers URLByAppendingPathComponent:@"OpenEmuXPCCommunicatorAgent"];
    XCTAssertTrue([files createDirectoryAtURL:helpers withIntermediateDirectories:YES attributes:nil error:NULL]);
    [self addTeardownBlock:^{ [files removeItemAtURL:app error:NULL]; }];

    NSBundle *bundle = [NSBundle bundleWithURL:app];
    XCTAssertNil([OEXPCCAgentConfiguration OEXPCC_agentProgramPathInBundle:bundle]);

    [files createFileAtPath:[agent path] contents:[NSData data] attributes:@{ NSFilePosixPermissions : @0644 }];
    XCTAssertNil([OEXPCCAgentConfiguration OEXPCC_agentProgramPathInBundle:bundle]);

    [files setAttributes:@{ NSFilePosixPermissions : @0755 } ofItemAtPath:[agent path] error:NULL];
    XCTAssertEqualObjects([OEXPCCAgentConfiguration OEXPCC_agentProgramPathInBundle:bundle], [agent path]);
}

- (void)testNothingIsSetUpUntilAsked
{
    XCTAssertNil([OEXPCCAgentConfiguration currentConfiguration]);
    XCTAssertNil([OEXPCCAgent defaultProcessIdentifier]);
    XCTAssertFalse([OEXPCCAgent canParseProcessArgumentsForDefaultAgent]);
}

@end
