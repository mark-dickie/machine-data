#ifndef C_MACHINE_READINGS_H
#define C_MACHINE_READINGS_H

#include <stdbool.h>
#include <stdint.h>

/// Running totals of busy and idle time for each processor core, in clock ticks.
/// Returns the number of cores written, or -1 when the kernel refuses.
int MDCoreTicks(uint32_t *busy, uint32_t *idle, int capacity);

typedef struct {
    uint64_t totalBytes;
    uint64_t pageSize;
    uint64_t appPages;
    uint64_t wiredPages;
    uint64_t compressedPages;
    uint64_t swapUsedBytes;
    int pressureLevel;
} MDMemory;

bool MDMemoryRead(MDMemory *out);

typedef struct {
    char name[16];
    uint64_t received;
    uint64_t sent;
} MDInterfaceCounters;

/// Bytes received and sent by every network interface since it came up.
/// Returns the number written, or -1 when the read fails.
int MDInterfaceCountersRead(MDInterfaceCounters *out, int capacity);

/// The IPv4 address of the named interface, written as text.
bool MDInterfaceAddress(const char *interfaceName, char *out, int capacity);

/// Bytes read from and written to every drive since startup.
bool MDStorageBytes(uint64_t *bytesRead, uint64_t *bytesWritten);

/// How busy the graphics processor is (0 to 100) and the memory it holds.
bool MDGraphicsRead(int *busyPercent, uint64_t *memoryInUseBytes);

/// Battery wear figures: charge cycles, and present and original capacity in mAh.
bool MDBatteryWear(int *cycles, int *presentCapacity, int *originalCapacity);

/// The model name Apple gives this Mac, such as "MacBook Pro".
bool MDProductName(char *out, int capacity);

typedef struct MDController MDController;

/// Opens the controller that reports fan speeds and power draw. NULL when unavailable.
MDController *MDControllerOpen(void);
void MDControllerClose(MDController *controller);
bool MDControllerReadNumber(MDController *controller, const char *key, double *out);

typedef struct {
    char name[64];
    double celsius;
} MDTemperature;

typedef struct MDThermometers MDThermometers;

/// Finds every temperature sensor the Mac exposes. NULL when there are none.
MDThermometers *MDThermometersOpen(void);
void MDThermometersClose(MDThermometers *thermometers);
int MDThermometersRead(MDThermometers *thermometers, MDTemperature *out, int capacity);

#endif
