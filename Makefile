TARGET := iphone:clang:latest:12.0
ARCHS := arm64
INSTALL_TARGET_PROCESSES = FreeFire

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = vesper

vesper_FILES = bypass.mm fishhook.c sigscan.c
vesper_CFLAGS = -fobjc-arc -O2 -I. -fblocks
vesper_OBJCFLAGS = -fobjc-arc
vesper_LDFLAGS = -Wl,-undefined,dynamic_lookup
vesper_FRAMEWORKS = Foundation UIKit

include $(THEOS_MAKE_PATH)/tweak.mk