#import <XCTest/XCTest.h>
#import "OEXPCCMatchMaker.h"

// What the agent does, over an anonymous listener: its own needs a launchd job.
@interface OEXPCCMatchMakerTests : XCTestCase <NSXPCListenerDelegate>
@end

@protocol OEXPCCTestService
- (void)answer:(void (^)(NSInteger))reply;
@end

@interface OEXPCCTestServiceObject : NSObject <OEXPCCTestService>
@end

@implementation OEXPCCTestServiceObject
- (void)answer:(void (^)(NSInteger))reply { reply(42); }
@end

@implementation OEXPCCMatchMakerTests
{
    OEXPCCMatchMaker *_matchMaker;
    NSXPCListener *_agentListener;
    NSXPCListener *_peerListener;
    NSMutableArray<NSXPCConnection *> *_connections;
}

- (void)setUp
{
    _connections = [NSMutableArray array];
    _matchMaker = [[OEXPCCMatchMaker alloc] initWithServiceName:@"ai.m37.GoRewind.OEXPCCAgent.unit-test"];
    _agentListener = [NSXPCListener anonymousListener];
    [_agentListener setDelegate:_matchMaker];
    [_agentListener resume];

    _peerListener = [NSXPCListener anonymousListener];
    [_peerListener setDelegate:self];
    [_peerListener resume];
}

- (void)tearDown
{
    [_connections makeObjectsPerformSelector:@selector(invalidate)];
    [_agentListener invalidate];
    [_peerListener invalidate];
}

- (BOOL)listener:(NSXPCListener *)listener shouldAcceptNewConnection:(NSXPCConnection *)connection
{
    [connection setExportedInterface:[NSXPCInterface interfaceWithProtocol:@protocol(OEXPCCTestService)]];
    [connection setExportedObject:[[OEXPCCTestServiceObject alloc] init]];
    [connection resume];
    return YES;
}

- (id<OEXPCCMatchMaking>)agent
{
    NSXPCConnection *connection = [[NSXPCConnection alloc] initWithListenerEndpoint:[_agentListener endpoint]];
    [connection setRemoteObjectInterface:[NSXPCInterface interfaceWithProtocol:@protocol(OEXPCCMatchMaking)]];
    [connection resume];
    [_connections addObject:connection];
    return [connection remoteObjectProxyWithErrorHandler:^(NSError *error) { XCTFail(@"%@", error); }];
}

- (void)expectAnswerFrom:(NSXPCListenerEndpoint *)endpoint
{
    XCTAssertNotNil(endpoint);
    XCTestExpectation *answered = [self expectationWithDescription:@"answered"];
    NSXPCConnection *connection = [[NSXPCConnection alloc] initWithListenerEndpoint:endpoint];
    [connection setRemoteObjectInterface:[NSXPCInterface interfaceWithProtocol:@protocol(OEXPCCTestService)]];
    [connection resume];
    [_connections addObject:connection];
    [[connection remoteObjectProxyWithErrorHandler:^(NSError *error) { XCTFail(@"%@", error); }] answer:^(NSInteger value) {
        XCTAssertEqual(value, 42);
        [answered fulfill];
    }];
    [self waitForExpectations:@[ answered ] timeout:5];
}

// Both calls are made here, on one thread, so the match maker's serial queue gets the registration first.
- (void)testEndpointRegisteredFirstReachesTheClient
{
    [self registerThenRetrieveWith:_matchMaker];
}

// The same over XPC. One connection delivers its messages in order; two would not.
- (void)testEndpointRegisteredFirstReachesTheClientOverXPC
{
    [self registerThenRetrieveWith:[self agent]];
}

- (void)registerThenRetrieveWith:(id<OEXPCCMatchMaking>)agent
{
    XCTestExpectation *registered = [self expectationWithDescription:@"registered"];
    XCTestExpectation *retrieved = [self expectationWithDescription:@"retrieved"];
    __block NSXPCListenerEndpoint *received = nil;

    [agent registerListenerEndpoint:[_peerListener endpoint] forIdentifier:@"recorder" completionHandler:^(BOOL success) {
        XCTAssertTrue(success);
        [registered fulfill];
    }];
    [agent retrieveListenerEndpointForIdentifier:@"recorder" completionHandler:^(NSXPCListenerEndpoint *endpoint) {
        received = endpoint;
        [retrieved fulfill];
    }];
    [self waitForExpectations:@[ registered, retrieved ] timeout:5];
    [self expectAnswerFrom:received];
}

- (void)testClientThatAsksFirstWaitsForTheEndpoint
{
    XCTestExpectation *waiting = [self expectationWithDescription:@"answered before the endpoint was registered"];
    [waiting setInverted:YES];
    XCTestExpectation *retrieved = [self expectationWithDescription:@"retrieved"];
    __block NSXPCListenerEndpoint *received = nil;

    [[self agent] retrieveListenerEndpointForIdentifier:@"recorder" completionHandler:^(NSXPCListenerEndpoint *endpoint) {
        received = endpoint;
        [waiting fulfill];
        [retrieved fulfill];
    }];
    [self waitForExpectations:@[ waiting ] timeout:0.5];

    XCTestExpectation *registered = [self expectationWithDescription:@"registered"];
    [[self agent] registerListenerEndpoint:[_peerListener endpoint] forIdentifier:@"recorder" completionHandler:^(BOOL success) {
        XCTAssertTrue(success);
        [registered fulfill];
    }];
    [self waitForExpectations:@[ registered, retrieved ] timeout:5];
    [self expectAnswerFrom:received];
}

- (void)testIdentifiersAreKeptApart
{
    XCTestExpectation *other = [self expectationWithDescription:@"answered another identifier"];
    [other setInverted:YES];

    [[self agent] registerListenerEndpoint:[_peerListener endpoint] forIdentifier:@"recorder" completionHandler:^(BOOL success) {}];
    [[self agent] retrieveListenerEndpointForIdentifier:@"nativeMessagingHost" completionHandler:^(NSXPCListenerEndpoint *endpoint) {
        [other fulfill];
    }];
    [self waitForExpectations:@[ other ] timeout:0.5];
}

@end
