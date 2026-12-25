# GUI helper for Ghidra GUI screenshots (analysis/ghidra-fidb-guide.md
# companion): jump the CodeBrowser cursor to a FID-matched function so
# the ppas_ name + plate comment are on screen, and open the Bookmarks
# window. Double-click in Script Manager; optional arg = hex address
# (default 14aa = ppas_close_file in HEXDUMP.COM).
def run():
    args = getScriptArgs()
    addr = args[0] if args else "14aa"
    currentAddress = toAddr(int(addr, 16))  # Jython wrapper -> setCurrentAddress
    prov = tool.getComponentProvider("Bookmarks")
    if prov is not None and not prov.isVisible():
        prov.setVisible(True)
    println("ppas80_gui_view: cursor at " + addr)
