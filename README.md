GoRewindProcessCommunicator
======================

GoRewindProcessCommunicator makes it easier to use the underlying OpenEmuXPCCommunicator library. 

Installation
-----------------

A Swift package for macOS 14 or later, with two products:

- `GoRewindProcessCommunicator`: a dynamic library, so an app and its frameworks share one copy and its connection state. Link it wherever it is imported, and embed it in the app (`Embed & Sign`).
- `OpenEmuXPCCommunicatorAgent`: the agent program. Copy it into the app with a `Copy Files` phase (Destination `Wrapper`, Subpath `Contents/Helpers`, `Code Sign On Copy`). Distribution builds must sign it like the app's other helpers.

Run the tests with `swift test`.

Usage
-----------------

Set up the connection in the app, which starts the agent. The folder receives the agent's launchd property list:
```
GoRewindProcessCommunicator.setupConnection(with: .customServiceNamePrefix("my-app"), launchAgentFrom: folder)
```

In the process the app launches, use the same prefix and no folder:
```
GoRewindProcessCommunicator.setupConnection(with: .customServiceNamePrefix("my-app"))
```

### Peer
```
var peer: GoRewindPeer<RemoteProtocol>!
...
let handler = LocalHandler()
peer = GoRewindPeer<RemoteProtocol>(handler: handler, 
                                    localProtocol: LocalProtocol.self, 
                                    remoteProtocol: RemoteProtocol.self, 
                                    currentContextIdentifier: ContextIdentifiers.mainApplication)
peer.onHandshake = { service in
    print("handshake")
}
peer.connect()
```

Both `RemoteProtocol` and `LocalProtocol` inherit from `GoRewindProcessProtocol`. `handler` object must adopt the `LocalProtocol`.

After handshake is successfull, `service` callback (or `peer.service`) can be used.

### GoRewindRunningProcess

`GoRewindRunningProcess` presumes the peer is already alive & running. Usage is very similar to `peer`:
```
let process: GoRewindRunningProcess<RemoteProtocol>?
...
let handler = LocalHandler()
process = GoRewindRunningProcess<RemoteProtocol>(localProtocol: LocalProtocol.self, 
                                                 remoteProtocol: RemoteProtocol.self, 
                                                 handler: handler, 
                                                 remoteContextIdentifier: ContextIdentifiers.mainApplication)
process?.onHandshake = {
    os_log("process:handshake")
}
os_log("process:connect...")
process?.connect()
...
process?.service?.doSomething()
```

### GoRewindProcess

`GoRewindProcess` is the same as `GoRewindRunningProcess`, except it also runs the executable.
```
var process: GoRewindProcess<RemoteProtocol>?
...
let handler = LocalHandler()
process = GoRewindProcess<RemoteProtocol>(launchUrl: URL(fileURLWithPath: "/path/to/executable"), 
                                        localProtocol: LocalProtocol.self, 
                                        remoteProtocol: RemoteProtocol.self, 
                                        handler: handler, 
                                        remoteContextIdentifier: ContextIdentifiers.mainApplication)
process?.onHandshake = { [weak self] in
    os_log("process:handshake")
}
process?.run()
```

Todo list
---------

+ Setup and `launchd` the agent on app installation 
+ Combine `GoRewindRunningProcess` and `GoRewindProcess` classes: start the executable only if it isn't running yet

---

OpenEmuXPCCommunicator
======================

OpenEmuXPCCommunicator allows you to create an XPC connection between two arbitrary processes that use the framework. The way it differs from a normal XPC service is that you can connect to multiple instances of the target process rather than being limited to one instance of the XPC service.

Unlike an XPC service, you are launching the companion process and shutting it down yourself. The framework allows you to transmit an NSXPCListenerEndpoint from one process to the other allowing you to create the direct XPC connection. Once the endpoint is sent the XPC Communicator service is no longer involved in the connection and can die at any moment. It can be woke up to open a new connection with a new process.

How does it work?
-----------------

The framework defines two classes allowing the processes to communicate. OEXPCCAgentConfiguration takes care of the middle-man agent that will send the connection from one process to the other. OEXPCCAgent allows you to send and receive the NSXPCListenerEndpoint to build the connection.

### OEXPCCAgentConfiguration

When a process wishes to create connections with other processes, it will first need to configure the middle-man using OEXPCCAgentConfiguration. This class registers a Launchd agent with a unique service name to which OEXPCCAgent will connect. It also declares two methods to generate launch arguments to send to the processes you want to communicate with.

Get the defaultConfiguration, create a unique identifier for your background process, and launch the background process with the result of -agentServiceNameProcessArgument and -processIdentifierArgumentForIdentifier:.

OEXPCCAgentConfiguration *configuration = [OEXPCCAgentConfiguration defaultConfiguration];

// NSUUID is a good way to get a unique identifier, but you can put anything here.
NSString *processIdentifier = [[NSUUID UUID] UUIDString];
NSArray *companionProcessArguments = @[
[configuration agentServiceNameProcessArgument],
[configuration processIdentifierArgumentForIdentifier:processIdentifier]
];

// Create and launch the companion process with the service arguments.
NSTask *companionProcessTask = [[NSTask alloc] init];
[companionProcessTask setLaunchPath:@"path/to/companion/process"];
[companionProcessTask setArguments:companionProcessArguments];

[companionProcessTask launch];

### OEXPCCAgent

OEXPCCAgent is needed on both sides of the connection, this is the class that will allow you to send and receive the NSXPCListenerEndpoint necessary to establish the connection. Create the NSXPCListenerEndpoint on one end and send it through the OEXPCCAgent with the identifier of the process to connect to.

Get the defaultAgent, register the endpoint on one side, retrieve the endpoint on the other, configure the connection, send your first message and the connection is established. The defaultAgent will automatically search for the launch arguments of the process or read the OEXPCCAgentConfiguration defaultConfiguration to establish the connection.

#### Process creating the connection

// Create an anonymousListener to allow the other process to connect to us.
NSXPCListener *listener = [NSXPCListener anonymousListener];
[listener setDelegate:listenerDelegate];
[listener resume];

// Create the endpoint and send it to the other process
NSXPCListenerEndpoint *endpoint = [listener endpoint];
[[OEXPCCAgent defaultAgent] registerListenerEndpoint:endpoint forIdentifier:[OEXPCCAgent defaultProcessIdentifier] completionHandler:
^(BOOL success)
{
NSLog(@"The other process did receive the endpoint: %d", success);
}];

- (BOOL)listener:(NSXPCListener *)listener shouldAcceptNewConnection:(NSXPCConnection *)newConnection
{
[newConnection setExportedInterface:[NSXPCInterface interfaceWithProtocol:@protocol(MyCommunicationProtocol)]]; 
[newConnection setExportedObject:self];
[newConnection resume];

return YES;
}

#### Process receiving the connection

id<MyCommunicationProtocol> remoteObjectProxy;

[[OEXPCCAgent defaultAgent] retrieveListenerEndpointForIdentifier:processIdentifier completionHandler:
^(NSXPCListenerEndpoint *endpoint)
{
processConnection = [[NSXPCConnection alloc] initWithListenerEndpoint:endpoint];
[processConnection setRemoteObjectInterface:[NSXPCInterface interfaceWithProtocol:@protocol(OEXPCCTestBackgroundService)]];
[processConnection resume];

remoteObjectProxy = [processConnection remoteObjectProxy];

// From now on you can communicate with the other process like you would with any XPC service.
[remoteObjectProxy handshake];
}];

Important
---------

### Tear Down

When your application is closing, call `GoRewindProcessCommunicator.terminate()`. It unloads the agent and removes its property list. The next start also unloads an agent left by an earlier run.

The agent runs from the application bundle. Only its property list is written, to the folder given to `setupConnection`.

### App Store

I have no idea if this framework is compatible with the App Store policies and I cannot test it. If anyone can test and tell me that would be great.

Todo list
---------

+ Add a per-connection timeout. When a process registers an endpoint or another attempts to retrieve an endpoint, we should be able to give a timeout so that the connection does not wait forever.
+ Allow to specify the name of the Mach service. Rather than using +defaultConfiguration which creates a unique Mach service, it should be possible to provide your own service name to have a unique agent that can be reused in later sessions.
