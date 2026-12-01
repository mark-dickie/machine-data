#include <math.h>
#include <stddef.h>
#include "CMachineReadings.h"

#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/storage/IOBlockStorageDriver.h>
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <mach/mach.h>
#include <net/if.h>
#include <net/if_dl.h>
#include <net/route.h>
#include <netinet/in.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/sysctl.h>

#pragma mark - Processor

int MDCoreTicks(uint32_t *busy, uint32_t *idle, int capacity) {
    natural_t count = 0;
    processor_info_array_t info = NULL;
    mach_msg_type_number_t infoCount = 0;
    host_t host = mach_host_self();
    kern_return_t result = host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &count, &info, &infoCount);
    mach_port_deallocate(mach_task_self(), host);
    if (result != KERN_SUCCESS) return -1;

    int cores = (int)count < capacity ? (int)count : capacity;
    for (int core = 0; core < cores; core++) {
        integer_t *ticks = info + core * CPU_STATE_MAX;
        busy[core] = (uint32_t)ticks[CPU_STATE_USER] + (uint32_t)ticks[CPU_STATE_SYSTEM] + (uint32_t)ticks[CPU_STATE_NICE];
        idle[core] = (uint32_t)ticks[CPU_STATE_IDLE];
    }
    vm_deallocate(mach_task_self(), (vm_address_t)info, infoCount * sizeof(integer_t));
    return cores;
}

#pragma mark - Memory

bool MDMemoryRead(MDMemory *out) {
    vm_statistics64_data_t stats;
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    vm_size_t pageSize = 0;
    host_t host = mach_host_self();
    kern_return_t result = host_statistics64(host, HOST_VM_INFO64, (host_info64_t)&stats, &count);
    host_page_size(host, &pageSize);
    mach_port_deallocate(mach_task_self(), host);
    if (result != KERN_SUCCESS || pageSize == 0) return false;

    memset(out, 0, sizeof(*out));
    out->pageSize = pageSize;
    out->appPages = stats.internal_page_count > stats.purgeable_count ? stats.internal_page_count - stats.purgeable_count : 0;
    out->wiredPages = stats.wire_count;
    out->compressedPages = stats.compressor_page_count;

    size_t size = sizeof(out->totalBytes);
    if (sysctlbyname("hw.memsize", &out->totalBytes, &size, NULL, 0) != 0) return false;

    struct xsw_usage swap;
    size = sizeof(swap);
    if (sysctlbyname("vm.swapusage", &swap, &size, NULL, 0) == 0) out->swapUsedBytes = swap.xsu_used;

    int level = 1;
    size = sizeof(level);
    if (sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, NULL, 0) != 0) level = 1;
    out->pressureLevel = level;
    return true;
}

#pragma mark - Network

int MDInterfaceCountersRead(MDInterfaceCounters *out, int capacity) {
    int mib[6] = {CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0};
    size_t length = 0;
    if (sysctl(mib, 6, NULL, &length, NULL, 0) < 0) return -1;
    char *buffer = malloc(length);
    if (buffer == NULL) return -1;
    if (sysctl(mib, 6, buffer, &length, NULL, 0) < 0) {
        free(buffer);
        return -1;
    }

    int found = 0;
    char *end = buffer + length;
    for (char *next = buffer; next + sizeof(struct if_msghdr) <= end && found < capacity;) {
        struct if_msghdr *header = (struct if_msghdr *)next;
        if (header->ifm_msglen < sizeof(struct if_msghdr) || header->ifm_msglen > (size_t)(end - next)) break;
        char *messageEnd = next + header->ifm_msglen;
        if (header->ifm_type == RTM_IFINFO2 && next + sizeof(struct if_msghdr2) + sizeof(struct sockaddr_dl) <= messageEnd) {
            struct if_msghdr2 *info = (struct if_msghdr2 *)header;
            struct sockaddr_dl *link = (struct sockaddr_dl *)(info + 1);
            if (link->sdl_family == AF_LINK && link->sdl_nlen > 0 && link->sdl_nlen < sizeof(out[found].name)
                && (const char *)link + offsetof(struct sockaddr_dl, sdl_data) + link->sdl_nlen <= messageEnd) {
                memcpy(out[found].name, link->sdl_data, link->sdl_nlen);
                out[found].name[link->sdl_nlen] = '\0';
                out[found].received = info->ifm_data.ifi_ibytes;
                out[found].sent = info->ifm_data.ifi_obytes;
                found++;
            }
        }
        next += header->ifm_msglen;
    }
    free(buffer);
    return found;
}

bool MDInterfaceAddress(const char *interfaceName, char *out, int capacity) {
    struct ifaddrs *list = NULL;
    if (getifaddrs(&list) != 0) return false;
    bool found = false;
    for (struct ifaddrs *entry = list; entry != NULL && !found; entry = entry->ifa_next) {
        if (entry->ifa_addr == NULL || entry->ifa_addr->sa_family != AF_INET) continue;
        if (strcmp(entry->ifa_name, interfaceName) != 0) continue;
        struct sockaddr_in *address = (struct sockaddr_in *)entry->ifa_addr;
        found = inet_ntop(AF_INET, &address->sin_addr, out, (socklen_t)capacity) != NULL;
    }
    freeifaddrs(list);
    return found;
}

#pragma mark - Registry helpers

static bool numberFrom(CFDictionaryRef dictionary, CFStringRef key, int64_t *out) {
    CFTypeRef value = CFDictionaryGetValue(dictionary, key);
    if (value == NULL || CFGetTypeID(value) != CFNumberGetTypeID()) return false;
    return CFNumberGetValue((CFNumberRef)value, kCFNumberSInt64Type, out);
}

static CFDictionaryRef copyDictionaryProperty(io_registry_entry_t entry, CFStringRef key) {
    CFTypeRef value = IORegistryEntryCreateCFProperty(entry, key, kCFAllocatorDefault, 0);
    if (value == NULL) return NULL;
    if (CFGetTypeID(value) != CFDictionaryGetTypeID()) {
        CFRelease(value);
        return NULL;
    }
    return (CFDictionaryRef)value;
}

static bool intProperty(io_registry_entry_t entry, CFStringRef key, int *out) {
    CFTypeRef value = IORegistryEntryCreateCFProperty(entry, key, kCFAllocatorDefault, 0);
    if (value == NULL) return false;
    bool ok = CFGetTypeID(value) == CFNumberGetTypeID() && CFNumberGetValue((CFNumberRef)value, kCFNumberIntType, out);
    CFRelease(value);
    return ok;
}

#pragma mark - Storage

bool MDStorageBytes(uint64_t *bytesRead, uint64_t *bytesWritten) {
    io_iterator_t iterator = IO_OBJECT_NULL;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(kIOBlockStorageDriverClass), &iterator) != KERN_SUCCESS) return false;

    uint64_t totalRead = 0, totalWritten = 0;
    bool any = false;
    io_registry_entry_t drive;
    while ((drive = IOIteratorNext(iterator)) != IO_OBJECT_NULL) {
        CFDictionaryRef statistics = copyDictionaryProperty(drive, CFSTR(kIOBlockStorageDriverStatisticsKey));
        if (statistics != NULL) {
            int64_t value = 0;
            if (numberFrom(statistics, CFSTR(kIOBlockStorageDriverStatisticsBytesReadKey), &value)) {
                totalRead += (uint64_t)value;
                any = true;
            }
            if (numberFrom(statistics, CFSTR(kIOBlockStorageDriverStatisticsBytesWrittenKey), &value)) {
                totalWritten += (uint64_t)value;
                any = true;
            }
            CFRelease(statistics);
        }
        IOObjectRelease(drive);
    }
    IOObjectRelease(iterator);
    if (!any) return false;
    *bytesRead = totalRead;
    *bytesWritten = totalWritten;
    return true;
}

#pragma mark - Graphics

bool MDGraphicsRead(int *busyPercent, uint64_t *memoryInUseBytes) {
    io_iterator_t iterator = IO_OBJECT_NULL;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) != KERN_SUCCESS) return false;

    bool any = false;
    int64_t busiest = 0, memory = 0;
    io_registry_entry_t accelerator;
    while ((accelerator = IOIteratorNext(iterator)) != IO_OBJECT_NULL) {
        CFDictionaryRef statistics = copyDictionaryProperty(accelerator, CFSTR("PerformanceStatistics"));
        if (statistics != NULL) {
            int64_t busy = 0, inUse = 0;
            if (numberFrom(statistics, CFSTR("Device Utilization %"), &busy)) {
                numberFrom(statistics, CFSTR("In use system memory"), &inUse);
                if (!any || busy > busiest) {
                    busiest = busy;
                    memory = inUse;
                }
                any = true;
            }
            CFRelease(statistics);
        }
        IOObjectRelease(accelerator);
    }
    IOObjectRelease(iterator);
    if (!any) return false;
    *busyPercent = (int)busiest;
    *memoryInUseBytes = (uint64_t)memory;
    return true;
}

#pragma mark - Battery and model

bool MDBatteryWear(int *cycles, int *presentCapacity, int *originalCapacity) {
    io_service_t battery = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"));
    if (battery == IO_OBJECT_NULL) return false;
    bool ok = intProperty(battery, CFSTR("CycleCount"), cycles)
        && intProperty(battery, CFSTR("AppleRawMaxCapacity"), presentCapacity)
        && intProperty(battery, CFSTR("DesignCapacity"), originalCapacity);
    IOObjectRelease(battery);
    return ok;
}

bool MDProductName(char *out, int capacity) {
    io_registry_entry_t product = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/product");
    if (product == IO_OBJECT_NULL) return false;
    CFTypeRef value = IORegistryEntryCreateCFProperty(product, CFSTR("product-name"), kCFAllocatorDefault, 0);
    IOObjectRelease(product);
    if (value == NULL) return false;

    bool ok = false;
    if (CFGetTypeID(value) == CFDataGetTypeID() && capacity > 0) {
        CFIndex length = CFDataGetLength((CFDataRef)value);
        if (length >= capacity) length = capacity - 1;
        memcpy(out, CFDataGetBytePtr((CFDataRef)value), (size_t)length);
        out[length] = '\0';
        ok = length > 0;
    }
    CFRelease(value);
    return ok;
}

#pragma mark - Fan and power controller

typedef struct {
    char major, minor, build, reserved;
    uint16_t release;
} ControllerVersion;

typedef struct {
    uint16_t version, length;
    uint32_t cpuPLimit, gpuPLimit, memPLimit;
} ControllerLimits;

typedef struct {
    uint32_t dataSize;
    uint32_t dataType;
    char dataAttributes;
} ControllerKeyInfo;

typedef struct {
    uint32_t key;
    ControllerVersion version;
    ControllerLimits limits;
    ControllerKeyInfo keyInfo;
    char result, status, command;
    uint32_t data32;
    unsigned char bytes[32];
} ControllerMessage;

enum { kControllerCall = 2, kControllerReadBytes = 5, kControllerReadKeyInfo = 9 };

struct MDController {
    io_connect_t connection;
};

static uint32_t fourCharacters(const char *text) {
    return ((uint32_t)(unsigned char)text[0] << 24) | ((uint32_t)(unsigned char)text[1] << 16)
        | ((uint32_t)(unsigned char)text[2] << 8) | (uint32_t)(unsigned char)text[3];
}

static bool controllerCall(MDController *controller, ControllerMessage *input, ControllerMessage *output) {
    size_t outputSize = sizeof(ControllerMessage);
    memset(output, 0, sizeof(*output));
    kern_return_t result = IOConnectCallStructMethod(controller->connection, kControllerCall, input, sizeof(ControllerMessage), output, &outputSize);
    return result == KERN_SUCCESS && output->result == 0;
}

MDController *MDControllerOpen(void) {
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (service == IO_OBJECT_NULL) return NULL;
    io_connect_t connection = IO_OBJECT_NULL;
    kern_return_t result = IOServiceOpen(service, mach_task_self(), 0, &connection);
    IOObjectRelease(service);
    if (result != KERN_SUCCESS) return NULL;

    MDController *controller = malloc(sizeof(MDController));
    if (controller == NULL) {
        IOServiceClose(connection);
        return NULL;
    }
    controller->connection = connection;
    return controller;
}

void MDControllerClose(MDController *controller) {
    if (controller == NULL) return;
    IOServiceClose(controller->connection);
    free(controller);
}

bool MDControllerReadNumber(MDController *controller, const char *key, double *out) {
    if (controller == NULL || strlen(key) != 4) return false;

    ControllerMessage input = {0}, info, value;
    input.key = fourCharacters(key);
    input.command = kControllerReadKeyInfo;
    if (!controllerCall(controller, &input, &info)) return false;

    input.keyInfo.dataSize = info.keyInfo.dataSize;
    input.command = kControllerReadBytes;
    if (!controllerCall(controller, &input, &value)) return false;

    uint32_t type = info.keyInfo.dataType, size = info.keyInfo.dataSize;
    if (type == fourCharacters("flt ") && size == 4) {
        float number;
        memcpy(&number, value.bytes, sizeof(number));
        if (!isfinite(number)) return false;
        *out = number;
        return true;
    }
    if (type == fourCharacters("ui8 ") && size == 1) {
        *out = value.bytes[0];
        return true;
    }
    if (type == fourCharacters("ui16") && size == 2) {
        *out = (double)(((uint32_t)value.bytes[0] << 8) | value.bytes[1]);
        return true;
    }
    if (type == fourCharacters("ui32") && size == 4) {
        *out = (double)(((uint32_t)value.bytes[0] << 24) | ((uint32_t)value.bytes[1] << 16) | ((uint32_t)value.bytes[2] << 8) | value.bytes[3]);
        return true;
    }
    return false;
}

#pragma mark - Thermometers

typedef struct __IOHIDEvent *IOHIDEventRef;
typedef struct __IOHIDServiceClient *IOHIDServiceClientRef;
typedef struct __IOHIDEventSystemClient *IOHIDEventSystemClientRef;

/* Apple does not publish these, so a later macOS may drop one. Each is linked weakly: a missing one is a null
   address the app can check for, where a strong link would stop the app from opening at all. */
#define MD_MAY_BE_MISSING __attribute__((weak_import))
extern IOHIDEventSystemClientRef IOHIDEventSystemClientCreate(CFAllocatorRef allocator) MD_MAY_BE_MISSING;
extern int IOHIDEventSystemClientSetMatching(IOHIDEventSystemClientRef client, CFDictionaryRef matching) MD_MAY_BE_MISSING;
extern CFArrayRef IOHIDEventSystemClientCopyServices(IOHIDEventSystemClientRef client) MD_MAY_BE_MISSING;
extern CFTypeRef IOHIDServiceClientCopyProperty(IOHIDServiceClientRef service, CFStringRef property) MD_MAY_BE_MISSING;
extern IOHIDEventRef IOHIDServiceClientCopyEvent(IOHIDServiceClientRef service, int64_t type, int32_t options, int64_t timestamp) MD_MAY_BE_MISSING;
extern double IOHIDEventGetFloatValue(IOHIDEventRef event, int32_t field) MD_MAY_BE_MISSING;

enum { kTemperatureEvent = 15, kTemperatureField = 15 << 16, kSensorPage = 0xff00, kTemperatureUsage = 5 };

struct MDThermometers {
    IOHIDEventSystemClientRef client;
    CFArrayRef services;
    CFIndex count;
    char (*names)[sizeof(((MDTemperature *)0)->name)];
};

MDThermometers *MDThermometersOpen(void) {
    if (IOHIDEventSystemClientCreate == NULL || IOHIDEventSystemClientSetMatching == NULL
        || IOHIDEventSystemClientCopyServices == NULL || IOHIDServiceClientCopyProperty == NULL
        || IOHIDServiceClientCopyEvent == NULL || IOHIDEventGetFloatValue == NULL) {
        return NULL;
    }

    int page = kSensorPage, usage = kTemperatureUsage;
    CFNumberRef pageNumber = CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &page);
    CFNumberRef usageNumber = CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &usage);
    const void *keys[] = {CFSTR("PrimaryUsagePage"), CFSTR("PrimaryUsage")};
    const void *values[] = {pageNumber, usageNumber};
    CFDictionaryRef matching = CFDictionaryCreate(kCFAllocatorDefault, keys, values, 2, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    CFRelease(pageNumber);
    CFRelease(usageNumber);

    IOHIDEventSystemClientRef client = IOHIDEventSystemClientCreate(kCFAllocatorDefault);
    if (client == NULL) {
        CFRelease(matching);
        return NULL;
    }
    IOHIDEventSystemClientSetMatching(client, matching);
    CFRelease(matching);

    CFArrayRef services = IOHIDEventSystemClientCopyServices(client);
    if (services == NULL || CFArrayGetCount(services) == 0) {
        if (services != NULL) CFRelease(services);
        CFRelease(client);
        return NULL;
    }

    CFIndex count = CFArrayGetCount(services);
    MDThermometers *thermometers = malloc(sizeof(MDThermometers));
    if (thermometers != NULL) thermometers->names = calloc((size_t)count, sizeof(*thermometers->names));
    if (thermometers == NULL || thermometers->names == NULL) {
        free(thermometers);
        CFRelease(services);
        CFRelease(client);
        return NULL;
    }
    thermometers->client = client;
    thermometers->services = services;
    thermometers->count = count;

    /* A sensor's name never changes, so it is asked for once. One with no name keeps an empty one and is skipped. */
    for (CFIndex index = 0; index < count; index++) {
        IOHIDServiceClientRef service = (IOHIDServiceClientRef)CFArrayGetValueAtIndex(services, index);
        CFTypeRef name = IOHIDServiceClientCopyProperty(service, CFSTR("Product"));
        if (name == NULL) continue;
        if (CFGetTypeID(name) != CFStringGetTypeID()
            || !CFStringGetCString((CFStringRef)name, thermometers->names[index], sizeof(*thermometers->names), kCFStringEncodingUTF8)) {
            thermometers->names[index][0] = '\0';
        }
        CFRelease(name);
    }
    return thermometers;
}

void MDThermometersClose(MDThermometers *thermometers) {
    if (thermometers == NULL) return;
    CFRelease(thermometers->services);
    CFRelease(thermometers->client);
    free(thermometers->names);
    free(thermometers);
}

int MDThermometersRead(MDThermometers *thermometers, MDTemperature *out, int capacity) {
    if (thermometers == NULL) return 0;
    int written = 0;
    for (CFIndex index = 0; index < thermometers->count && written < capacity; index++) {
        if (thermometers->names[index][0] == '\0') continue;
        IOHIDServiceClientRef service = (IOHIDServiceClientRef)CFArrayGetValueAtIndex(thermometers->services, index);
        IOHIDEventRef event = IOHIDServiceClientCopyEvent(service, kTemperatureEvent, 0, 0);
        if (event == NULL) continue;
        memcpy(out[written].name, thermometers->names[index], sizeof(out[written].name));
        out[written].celsius = IOHIDEventGetFloatValue(event, kTemperatureField);
        CFRelease(event);
        written++;
    }
    return written;
}
