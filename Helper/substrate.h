// substrate.h — routes to CaptainHook.h (Esp/CaptainHook.h)
#pragma once
#include <objc/runtime.h>
#include <objc/message.h>
#include <mach-o/dyld.h>
#include <mach/mach.h>
#include "CaptainHook.h"

// substrate's ObjC method hook — CaptainHook doesn't ship this
#ifndef MSHookMessageEx
static void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old) {
    Method m = class_getInstanceMethod(_class, message);
    if (!m) m = class_getClassMethod(_class, message);
    if (!m) return;
    IMP prev = method_setImplementation(m, hook);
    if (old) *old = prev;
}
#endif