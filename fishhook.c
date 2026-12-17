#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach-o/nlist.h>
#include <mach-o/loader.h>
#include <mach/mach.h>
#include <mach/vm_map.h>
#include <stdint.h>

struct rebind { const char *name; void *replacement; void **replaced; };

static int make_page_writable(void *addr, size_t len) {
    vm_address_t page = (vm_address_t)addr & ~(vm_page_size - 1);
    vm_size_t map_len = ((vm_address_t)addr + len - page + vm_page_size - 1) & ~(vm_page_size - 1);
    kern_return_t kr = mach_vm_protect(mach_task_self(),
                                       (mach_vm_address_t)page,
                                       (mach_vm_size_t)map_len,
                                       FALSE,
                                       VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    return (kr == KERN_SUCCESS);
}

static int fishhook_rebind(struct rebind *r, int n) {
    uint32_t nimg = _dyld_image_count();
    for (uint32_t img = 0; img < nimg; img++) {
        const char *name = _dyld_get_image_name(img);
        if (!name || !strstr(name, "UnityFramework")) continue;
        struct mach_header_64 *mh = (struct mach_header_64 *)_dyld_get_image_header(img);
        if (!mh) continue;

        struct symtab_command *symtab = NULL;
        struct dysymtab_command *dysym = NULL;
        struct load_command *lc = (struct load_command *)(mh + 1);
        for (uint32_t i = 0; i < mh->ncmds; i++) {
            if (lc->cmd == LC_SYMTAB) symtab = (struct symtab_command *)lc;
            else if (lc->cmd == LC_DYSYMTAB) dysym = (struct dysymtab_command *)lc;
            lc = (struct load_command *)((uintptr_t)lc + lc->cmdsize);
        }
        if (!symtab || !dysym) continue;

        // mh is ALREADY slid - do NOT add slide again
        struct nlist_64 *nl = (struct nlist_64 *)((uintptr_t)mh + symtab->symoff);
        char *str = (char *)((uintptr_t)mh + symtab->stroff);
        uint32_t *indirects = (uint32_t *)((uintptr_t)mh + dysym->indirectsymoff);

        struct load_command *lc2 = (struct load_command *)(mh + 1);
        for (uint32_t k = 0; k < mh->ncmds; k++) {
            if (lc2->cmd == LC_SEGMENT_64) {
                struct segment_command_64 *seg = (struct segment_command_64 *)lc2;
                if (!strcmp(seg->segname, "__DATA") || !strcmp(seg->segname, "__DATA_CONST")) {
                    struct section_64 *sec = (struct section_64 *)(seg + 1);
                    for (uint32_t s = 0; s < seg->nsects; s++) {
                        if (sec->flags & (S_LAZY_SYMBOL_POINTERS | S_NON_LAZY_SYMBOL_POINTERS)) {
                            void **ptrs = (void **)((uintptr_t)mh + sec->addr);
                            size_t ptrs_size = sec->size;
                            make_page_writable(ptrs, ptrs_size);
                            for (uint32_t p = 0; p < ptrs_size / sizeof(void *); p++) {
                                uint32_t idx = indirects[sec->reserved1 + p];
                                if (idx == 0 || idx >= symtab->nsyms) continue;
                                struct nlist_64 *e = &nl[idx];
                                if (e->n_un.n_strx == 0) continue;
                                const char *sname = str + e->n_un.n_strx;
                                if (*sname == '_') sname++;
                                for (int j = 0; j < n; j++) {
                                    if (strcmp(sname, r[j].name) != 0) continue;
                                    if (r[j].replaced && !*r[j].replaced) *r[j].replaced = ptrs[p];
                                    ptrs[p] = r[j].replacement;
                                }
                            }
                        }
                        sec++;
                    }
                }
            }
            lc2 = (struct load_command *)((uintptr_t)lc2 + lc2->cmdsize);
        }
    }
    return 0;
}

void fishhook_apply(struct rebind *r, int n) { fishhook_rebind(r, n); }