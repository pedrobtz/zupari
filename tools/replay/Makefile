# The replay driver: the package's PARI and its bridge, without R.
#
#   make -C tools/replay -j4                        build/replay
#   make -C tools/replay -j4 BUILD=build-san \
#     SAN="-fsanitize=address,undefined"            the same, instrumented
#
# GNU make; never used by R's build.
BUILD = build
SAN =
CC = cc
CFLAGS = -O2 -g
PARI = ../../src/vendor/pari
ALL_CFLAGS = $(CFLAGS) -fno-strict-aliasing $(SAN)
INCLUDES = -I$(PARI)/generated -I$(PARI)/src/headers

SOURCES := $(shell find $(PARI) -name '*.c' | grep -v /systems/)
ifeq ($(OS),Windows_NT)
SOURCES += $(PARI)/src/systems/mingw/mingw.c
endif
HEADERS := $(shell find $(PARI) -name '*.h')
BRIDGE = $(BUILD)/bridge.o $(BUILD)/ticker.o
OBJECTS := $(patsubst $(PARI)/%.c,$(BUILD)/pari/%.o,$(SOURCES))

all: $(BUILD)/replay $(BUILD)/selftest

$(BUILD)/replay: $(BUILD)/replay.o $(BUILD)/whatnow.o $(BRIDGE) $(OBJECTS)
	$(CC) $(ALL_CFLAGS) -o $@ $^ -lm -lpthread

# The library alone, for another driver to link (tools/fuzz).
$(BUILD)/libzupari.a: $(BRIDGE) $(OBJECTS)
	rm -f $@
	$(AR) rcs $@ $^

$(BUILD)/selftest: $(BUILD)/selftest.o $(BRIDGE) $(OBJECTS)
	$(CC) $(ALL_CFLAGS) -o $@ $^ -lm -lpthread

$(BUILD)/replay.o $(BUILD)/selftest.o: $(BUILD)/%.o: %.c ../../src/bridge.h $(HEADERS)
	@mkdir -p $(@D)
	$(CC) $(ALL_CFLAGS) $(INCLUDES) -c -o $@ $<

$(BUILD)/whatnow.o: corpus/whatnow.c $(HEADERS)
	@mkdir -p $(@D)
	$(CC) $(ALL_CFLAGS) $(INCLUDES) -c -o $@ $<

$(BRIDGE): $(BUILD)/%.o: ../../src/%.c ../../src/bridge.h ../../src/ticker.h $(HEADERS)
	@mkdir -p $(@D)
	$(CC) $(ALL_CFLAGS) $(INCLUDES) -c -o $@ $<

$(BUILD)/pari/%.o: $(PARI)/%.c $(HEADERS)
	@mkdir -p $(@D)
	$(CC) $(ALL_CFLAGS) $(INCLUDES) -c -o $@ $<

clean:
	rm -rf $(BUILD)

.PHONY: all clean
