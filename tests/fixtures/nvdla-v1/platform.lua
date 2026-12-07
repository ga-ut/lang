-- NVIDIA QBox nvdlav1 configuration. Run from a private build directory.
CPU = {
    library = "libqbox-nvdla.so",
    extra_arguments = "-machine virt -cpu cortex-a57 -smp 1 -m 256 " ..
        "-display none -monitor none -net none -no-reboot -kernel guest.img " ..
        "-chardev stdio,id=gaut,logfile=guest.uart -serial chardev:gaut"
}

ram = {
    size = 16384,
    target_port = { base_addr = 0xc0000000, high_addr = 0xc0ffffff }
}

nvdla = {
    irq_number = 176,
    csb_port = { base_addr = 0x10200000, high_addr = 0x1021ffff }
}
