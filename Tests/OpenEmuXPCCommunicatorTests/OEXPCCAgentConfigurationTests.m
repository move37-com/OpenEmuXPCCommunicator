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

// The default agent is one per process, so this is the only test that makes it. Nothing is sent to it.
- (void)testALookupWithoutAServiceNameDoesNotStopALaterOne
{
    XCTAssertNil([OEXPCCAgent defaultAgentWithServiceName:nil errorHandler:nil]);

    OEXPCCAgent *agent = [OEXPCCAgent defaultAgentWithServiceName:@"ai.m37.GoRewind.OEXPCCAgent.unit-test" errorHandler:nil];
    XCTAssertEqualObjects([agent serviceName], @"ai.m37.GoRewind.OEXPCCAgent.unit-test");

    // Once made it stays, whatever name is asked for.
    XCTAssertEqual([OEXPCCAgent defaultAgentWithServiceName:nil errorHandler:nil], agent);
    XCTAssertEqual([OEXPCCAgent defaultAgentWithServiceName:@"ai.m37.GoRewind.OEXPCCAgent.other" errorHandler:nil], agent);
}

@end
