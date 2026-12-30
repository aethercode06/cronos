import struct, zstandard, sys
d=zstandard.ZstdDecompressor()
with open(sys.argv[1],'rb') as f, open(sys.argv[2],'wb') as g:
    assert f.read(4)==b'GWZ1'
    while True:
        h=f.read(8)
        if len(h)<8: break
        a,b=struct.unpack('<II',h); g.write(d.decompress(f.read(b),max_output_size=a))
