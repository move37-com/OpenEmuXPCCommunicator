/*
 Copyright (c) 2013, OpenEmu Team

 Redistribution and use in source and binary forms, with or without
 modification, are permitted provided that the following conditions are met:
     * Redistributions of source code must retain the above copyright
       notice, this list of conditions and the following disclaimer.
     * Redistributions in binary form must reproduce the above copyright
       notice, this list of conditions and the following disclaimer in the
       documentation and/or other materials provided with the distribution.
     * Neither the name of the OpenEmu Team nor the
       names of its contributors may be used to endorse or promote products
       derived from this software without specific prior written permission.

 THIS SOFTWARE IS PROVIDED BY OpenEmu Team ''AS IS'' AND ANY
 EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
 WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
 DISCLAIMED. IN NO EVENT SHALL OpenEmu Team BE LIABLE FOR ANY
 DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
 (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
  LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
 ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
 (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
  SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
 */

#import "OEXPCCAgentConfiguration.h"
#import "OEXPCCAgentConfiguration_Internal.h"
#import <os/log.h>

NSString *const _OEXPCCAgentServiceNameArgumentPrefix = @"--ai.m37.GoRewind.OEXPCCAgent.ServiceName=";
NSString *const _OEXPCCAgentProcessIdentifierArgumentPrefix = @"--ai.m37.GoRewind.OEXPCCAgent.ProcessIdentifier=";
NSString *const _OEXPCCAgentServiceNamePrefix = @"ai.m37.GoRewind.OEXPCCAgent.";

@implementation OEXPCCAgentConfiguration
{
    NSString *_serviceNameArgument;
    NSString *_agentPlistPath;
    NSString *_agentProcessPath;
}

+ (OEXPCCAgentConfiguration *)defaultConfigurationWithName:(nullable NSString *)name applicationSupportDirectory:(NSURL *)applicationSupportDirectory
{
    if (name == nil) {
        name = [[NSUUID UUID] UUIDString];
    }
    
    return (OEXPCCAgentConfiguration *_Nonnull)[self OEXPCC_defaultConfigurationCreateIfNeeded:YES withName:name applicationSupportDirectory:applicationSupportDirectory];
}

+ (nullable OEXPCCAgentConfiguration *)currentConfiguration
{
    return [self OEXPCC_defaultConfigurationCreateIfNeeded:NO withName:nil applicationSupportDirectory:nil];
}

+ (nullable OEXPCCAgentConfiguration *)OEXPCC_defaultConfigurationCreateIfNeeded:(BOOL)createIfNeeded withName:(nullable NSString *)name applicationSupportDirectory:(nullable NSURL *)applicationSupportDirectory
{
    static OEXPCCAgentConfiguration *sharedInstance = nil;

    if(createIfNeeded)
    {
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            sharedInstance = [[OEXPCCAgentConfiguration alloc] initWithName:name applicationSupportDirectory:applicationSupportDirectory];
        });
    }

    return sharedInstance;
}

- (instancetype)initWithName:(nullable NSString *)name applicationSupportDirectory:(NSURL *)applicationSupportDirectory
{
    if((self = [super init]))
    {
        _serviceName = [@[ _OEXPCCAgentServiceNamePrefix, name ] componentsJoinedByString:@""];
        _serviceNameArgument = [@[ _OEXPCCAgentServiceNameArgumentPrefix, _serviceName ] componentsJoinedByString:@""];

        _agentProcessPath = [self OEXPCC_originalAgentProgramPath];
        _agentPlistPath = [[[applicationSupportDirectory URLByAppendingPathComponent:_serviceName] URLByAppendingPathExtension:@"plist"] path];

        [self OEXPCC_setUpAgent];
    }
    return self;
}

- (void)OEXPCC_setUpAgent
{
    // Unload the old one
    [self tearDownAgent];
    
    [[self OEXPCC_propertyListForAgent] writeToFile:_agentPlistPath atomically:YES];
    [self OEXPCC_runLaunchctl:@"load"];
}

- (void)tearDownAgent
{
    [self OEXPCC_runLaunchctl:@"unload"];
    [[NSFileManager defaultManager] removeItemAtPath:_agentPlistPath error:NULL];
}

- (void)OEXPCC_runLaunchctl:(NSString *)command
{
    NSTask *launchctlTask = [[NSTask alloc] init];

    [launchctlTask setExecutableURL:[NSURL fileURLWithPath:@"/bin/launchctl"]];
    [launchctlTask setArguments:@[ command, _agentPlistPath ]];
    [launchctlTask setStandardOutput:[NSFileHandle fileHandleWithStandardOutput]];

    NSError *error = nil;
    if(![launchctlTask launchAndReturnError:&error])
    {
        os_log_error(OS_LOG_DEFAULT, "launchctl %{public}@ did not start: %{public}@", command, error);
        return;
    }
    [launchctlTask waitUntilExit];
}

- (NSString *)agentServiceNameProcessArgument
{
    return _serviceNameArgument;
}

- (NSString *)processIdentifierArgumentForIdentifier:(NSString *)identifier
{
    return [@[ _OEXPCCAgentProcessIdentifierArgumentPrefix, identifier ] componentsJoinedByString:@""];
}

- (NSString *)OEXPCC_originalAgentProgramPath
{
    NSString *path = [[self class] OEXPCC_agentProgramPathInBundle:[NSBundle mainBundle]];
    if(path == nil) @throw [NSException exceptionWithName:NSInternalInconsistencyException reason:@"OpenEmuXPCCommunicatorAgent is missing from the application's Contents/Helpers." userInfo:nil];

    return path;
}

+ (nullable NSString *)OEXPCC_agentProgramPathInBundle:(NSBundle *)bundle
{
    NSString *path = [[[bundle bundleURL] URLByAppendingPathComponent:@"Contents/Helpers/OpenEmuXPCCommunicatorAgent"] path];

    return [[NSFileManager defaultManager] isExecutableFileAtPath:path] ? path : nil;
}

- (NSDictionary *)OEXPCC_propertyListForAgent
{
    return @{
        @"Label" : _serviceName,
        @"ProgramArguments" : @[_agentProcessPath, _serviceName],
        @"MachServices" : @{ _serviceName : @{ } }
    };
}

@end
