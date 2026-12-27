// More names for objc_msgSend, as in names.c of the app, and no other C.
#define NAME(n) __asm__(".text\n.p2align 2\n.globl _film_msg_" #n "\n_film_msg_" #n ": b _objc_msgSend\n");
NAME(f)
NAME(ff)
NAME(4f)
NAME(of)
NAME(get_f)
