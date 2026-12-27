// More names for objc_msgSend, and no other C: the top of cocoa.blood says why they are needed.
// Each is a single jump, so whatever a call passes arrives untouched.
#define NAME(n) __asm__(".text\n.p2align 2\n.globl _systole_msg_" #n "\n_systole_msg_" #n ": b _objc_msgSend\n");
NAME(f)
NAME(ff)
NAME(of)
NAME(4f)
NAME(6f)
NAME(window)
NAME(popover)
NAME(timer)
NAME(get_f)
NAME(area)
NAME(layer_time)
NAME(menu)
NAME(wash)
NAME(shot)
