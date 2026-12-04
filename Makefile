export TARGET = iphone:clang:latest:12.0
export ARCHS = arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = AppDowngrader12
SUBPROJECTS += AppStoreUI DaemonHook

include $(THEOS_MAKE_PATH)/aggregate.mk
