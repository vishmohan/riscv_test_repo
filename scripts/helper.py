#! /usr/bin/env python3

#=================================
# Helper script for paging
# functions:
#1. init_satp 
#    - given ppn, asid, mode display value to write into satp csr
#2. split_va
#    - partition given virtual address into vpn given the paging mode, page size
#3. make_leaf_pte
#    - construct a leaf pte entry given the pa
#4. make_nonleaf_pte
#    - construct a non leaf pte entry given the pa

#Example:
#helper.py --nonleaf_pte 0x80004000 [non leaf pte pointing to the address provided]
#helper.py --leaf_pte 0x80002000 --leaf_level 1 --pte_type sv39 [leaf entry for a 2M page]
#=================================
import getopt
import sys

verbose = False
nonleaf_pte = None
satp_params = {}
vpn = {}
va = {}
leaf_pte = {}
paging_modes = {"sv32": 1, "sv39": 8, "sv48": 9, "sv57" : 0xa}

default_pte_attrs     = {'v': 1, 'r': 1, 'w': 1, 'x': 1, 'u': 0, 'g': 0, 'a': 1, 'd': 1}
default_pte_positions = {'v': 0, 'r': 1, 'w': 2, 'x': 3, 'u': 4, 'g': 5, 'a': 6, 'd': 7}

#if sv32 then levels = 2 (l1, l0), vpnbits = 10, leaflevel = l1 if 4m else l0
#other paging modes to be added - no change required to split_va routine
mode_config = {
        "sv32": {"levels": 2, "vpnbits": 10, "pagesize": {"4k": 0, "4m": 1}}, 
        "sv39": {"levels": 3, "vpnbits":  9, "pagesize": {"4k": 0, "2m": 1, "1g": 2}},
}

def getargs():
    options, remainder = getopt.getopt(sys.argv[1:],'',
                        [
                         #satp switches
                         'satp_addr=', 'satp_asid=', 'satp_mode=', 
                         #vaddr/vpn switches
                         'vaddr=', 'va_mode=','va_page_size=',
                         #leaf_pte
                         'leaf_pte=', 'leaf_level=', 'pte_type=',
                         #nonleaf_pte
                         'nonleaf_pte=',
                         #debug messages
                         'verbose'
                         ]
                        )

    global verbose
    global nonleaf_pte

    for opt,arg in options:
        if opt=='--satp_addr':
            satp_params["ppn"] = (int(arg,16)>>12)
        elif opt=='--satp_asid':
            satp_params["asid"] = int(arg,16)
        elif opt=='--satp_mode':
            satp_params["mode"] = paging_modes[arg.lower()]
        elif opt=='--vaddr':
            va["value"] = int(arg,16)
        elif opt=='--va_mode':
            va["mode"] = arg.lower()
        elif opt=='--va_page_size':
            va["pagesize"] = arg.lower()
        elif opt=='--leaf_pte':
            leaf_pte["ppn"] = int(arg,16)>>12
        elif opt=='--leaf_level':
            leaf_pte["level"] = int(arg)
        elif opt=='--pte_type':
            leaf_pte["pte_type"] = arg.lower()
        elif opt=='--nonleaf_pte':
            nonleaf_pte = int(arg,16)
        elif opt=='--verbose':
            verbose = True
        else:
            pass


def debug(msg):
    ''' print debug message in verbose mode '''
    if verbose:
        print(msg)

def init_satp():
    ''' populate the csrvalue using mode, asid and ppn bits '''
    satp_value = 0
    mode = satp_params.get("mode",0)
    asid = satp_params.get("asid",0)
    ppn = satp_params.get("ppn",0)
    if  mode==paging_modes["sv32"]:
        satp_value = (mode<<31) | (asid<<22) | (ppn)
    else:
        satp_value = (mode<<60) | (asid<<44) | (ppn)
    satp_params["csrval"] = satp_value

def split_va():
    ''' extract va and split into vpns and offset '''
    vpn.clear()
    va_mode = va.get("mode")                #paging mode
    va_size = va.get("pagesize","4k")       #pagesize
    va_val  = va.get("value", 0)            #value of the address
    debug(f"va is {hex(va_val)}")
    config  = mode_config[va_mode]          #load config for the appropriate paging mode
    vpnbits = config["vpnbits"]
    vpnmask = (1<<vpnbits)-1                #vpnmask for extracting vpn
    numlevels = config["levels"]            #howmany levels ?
    debug(f"vpnbits is {hex(vpnbits)}")
    debug(f"vpnmask is {hex(vpnmask)}")
    debug(f"numlevels is {hex(numlevels)}")
    leaflevel = config["pagesize"][va_size]   #extract leaflevel info 
    offsetbits = (12 + (leaflevel * vpnbits)) #number of bits in the offset
    offsetmask = (1<<offsetbits) - 1          #offset mask to be applied to va
    debug(f"offsetmask is {hex(offsetmask)}")
    offset   = va_val & offsetmask            #extract offset from va
    debug(f"offset is {hex(offset)}")
    for level in range(numlevels-1,leaflevel-1, -1):
        vpn[f"vpn{level}"] = (va_val>>(12+(level*vpnbits))) & vpnmask
    vpn["offset"] = offset    

def make_leaf_pte(leaf_pte,default=True, attrs=None):
    ''' generate leaf entry from the provided pte dictionary '''
    ppn = leaf_pte["ppn"]
    pte_type = leaf_pte["pte_type"]
    level = leaf_pte["level"]
    vpnbits = mode_config[pte_type]["vpnbits"] #provides number of vpnbits 9 for {sv39,sv48,sv57} , 10 for sv32
    ppn = (ppn>>(level * vpnbits)) #if level is not 0 then adjust ppn to the appropriate level(for non 4k pages)
    ppn =  ppn<<(10 + level * vpnbits) #ppn[0] begins at bit 10 of pte, ppn[1] is the at 10+vpnbits etc 
    pte_attr = 0
    active_pte_attrs = default_pte_attrs if default else (attrs or {})
    for k,v in active_pte_attrs.items():
        pte_attr |= v << default_pte_positions[k]
    leaf_pte_entry = ppn | pte_attr
    return leaf_pte_entry

def make_nonleaf_pte(pa,default=True,v=0):
    ''' generate nonleaf entry from the provided physical address '''
    ppn = (pa>>12)<<10
    valid_bit = 1 if default else (1 if v else 0)
    nonleaf_pte_entry = ppn | valid_bit
    return nonleaf_pte_entry
    

def main():
    getargs()
    if satp_params:
        init_satp()
        print({k: hex(v) for k,v in satp_params.items()})

    if va:
        split_va()
        print({ k: hex(v) for k,v in vpn.items() })

    if leaf_pte: 
        print({k:v for k,v in leaf_pte.items()})
        print(hex(make_leaf_pte(leaf_pte)))

    if nonleaf_pte:
        print(hex(make_nonleaf_pte(nonleaf_pte)))


if __name__ == "__main__":
    main()
