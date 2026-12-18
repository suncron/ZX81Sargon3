"""Standalone build (pinned pyz80 and ZXTools); no predecessor binaries used."""
import argparse
from hashlib import sha256
import json, os, pickle, shutil, subprocess, tempfile
from pathlib import Path

HERE=Path(__file__).resolve().parent
STEM='SARGON-EXPANDED'
TOOLS={'zxtext2p.exe':'b9823b4771ef854464fbee226de0642831074fccf4e2bb033500677d7db0a3e8','zxtool.exe':'600bdc1d5570b494f7ef655b7ea5d032d93c3eecbf5815abcb9737347e815dfa'}

def sha(x):return sha256(x).hexdigest()

def pack(blob):
    """Optimal literal/backreference parse for fixed_decode's existing format."""
    n=len(blob);cost=[0]*(n+1);next_=[None]*n
    for i in range(n-1,-1,-1):
        lim=min(127,n-i)
        size,k=min((cost[i+k]+k+1,k) for k in range(1,lim+1))
        use=(k,0);best=2
        for d in range(1,min(256,i)+1):
            if blob[i:i+2]!=blob[i-d:i-d+2]:continue
            j=2
            while j<lim and blob[i+j]==blob[i+j-d]:j+=1
            if j<=best:continue
            for k in range(best+1,j+1):
                alt=cost[i+k]+2
                if alt<size:size,use=alt,(k,d)
            best=j
        cost[i]=size;next_[i]=use
    out=bytearray();i=0
    while i<n:
        k,d=next_[i]
        if d:out.extend((128+k,d-1))
        else:out.append(k);out.extend(blob[i:i+k])
        i+=k
    assert len(out)==cost[0]
    out.append(0)
    got=bytearray();i=0
    while k:=out[i]:
        i+=1
        if k>=128:
            d=out[i]+1;i+=1
            for _ in range(k-128):got.append(got[-d])
        else:got.extend(out[i:i+k]);i+=k
    assert bytes(got)==blob
    return out

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--offline',action='store_true');p.add_argument('--measure',action='store_true',help='Measure a prospective link; never emit a P-file when the guarded low arena cannot fit.');x=p.parse_args()
    t=Path(os.environ['ZX81_ZXTOOLS']);assert all(sha((t/k).read_bytes())==v for k,v in TOOLS.items())
    with tempfile.TemporaryDirectory(prefix='build-',dir=HERE) as name:
        w=Path(name)
        def run(*cmd):subprocess.run(cmd,cwd=w,check=True)
        for ext in ('asm','bas'):shutil.copyfile(HERE/'source'/f'{STEM}.{ext}',w/f'{STEM}.{ext}')
        def asm():
            run('uv','tool','run',*(['--offline'] if x.offline else []),'--from','pyz80==1.3.0','pyz80',f'--obj={STEM}.bin','--exportfile=symbols.export',f'{STEM}.asm')
            return (w/f'{STEM}.bin').read_bytes(),pickle.loads((w/'symbols.export').read_bytes())
        generated='root-packed.inc' in (w/f'{STEM}.asm').read_text('ascii')
        ui_packed='ui-packed.inc' in (w/f'{STEM}.asm').read_text('ascii')
        if generated:
            for f in ('root-packed.inc','ui-packed.inc'):(w/f).write_text('    defb 0\n','ascii')
        blob,labels=asm()
        size=labels['ec_image_end']-labels['entry'];ov=blob[size:size+777];ui=blob[size+777:];u=b''
        assert len(ov)==labels['ov_end']-labels['ov_target']==777
        if generated:
            if ui_packed:
                assert labels['list_ext_end']<=labels['ui_overlay']<labels['ui_overlay_end']<=labels['turn_arena_end']
                assert len(ui)==labels['ui_overlay_end']-labels['ui_overlay']
                u=pack(ui)
            z=pack(ov)
            for f,d in (('root-packed.inc',z),('ui-packed.inc',u)):
                (w/f).write_text(''.join('    defb '+','.join(map(str,d[i:i+16]))+'\n' for i in range(0,len(d),16)),'ascii')
            blob,labels=asm();size=labels['ec_image_end']-labels['entry']
            assert blob[size:]==ov+ui and blob[size-len(z)-len(u):size]==z+u
        # The timed search skips the title with SET 4,L, not an absolute load.
        assert labels['live_banks'] ^ labels['live_title_end'] == 16
        assert labels['live_title_end'] - labels['live_banks'] == 16
        rows=3*(labels['LIST_ROW_WIDTH']+1)
        assert labels['live_banks_end']-labels['live_move_rows']==rows
        modal_bytes=labels['list_header_end']-labels['list_header']+rows+19
        assert modal_bytes<=labels['LIST_BYTES']<labels['turn_arena_end']-labels['list_dfile']
        resident=blob[:size]
        name=f'{STEM}.p';img=w/name
        run(str(t/'zxtext2p.exe'),'-o',name,f'{STEM}.bas')
        (w/'temp.q').write_bytes(b'\x00\x01'+(size+2).to_bytes(2,'little')+img.read_bytes()[120:121]+resident+b'\x76')
        run(str(t/'zxtool.exe'),name,'insert');run(str(t/'zxtool.exe'),name,'auto=10')
        image=bytearray(img.read_bytes());origin=0x4009
        def word(a):i=a-origin;return int.from_bytes(image[i:i+2],'little')
        df,vs=word(0x400c),word(0x4010)
        assert image[df-origin:vs-origin]==b'\x76'+(bytes(32)+b'\x76')*24
        for a in (0x400e,0x4010,0x4014,0x4016,0x401a,0x401c,0x4029):
            value=word(a)
            if value>=vs:i=a-origin;image[i:i+2]=(value-768).to_bytes(2,'little')
        image[df-origin:vs-origin]=b'\x76'*25
        pins={k:sha(v) for k,v in {'p':image,'native':resident,'overlay':ov,'labels':(json.dumps(labels,indent=2)+'\n').encode('ascii')}.items()}
        slack=labels['search_arena']-word(0x401c)-12
        layout=dict(bytes=len(image),resident=size,packed=len(z) if generated else 650,ui_packed=len(u),ui_bytes=len(ui),estimated_entry_slack=slack,searchArena=[labels['search_arena'],labels['turn_arena_end']],nativeDataEnd=labels['clock_end'],coldOverlay=[labels['ov_target'],labels['ov_end']],pins=pins)
        print(json.dumps(layout))
        if x.measure:
            if target:=os.environ.get('ZX_ASSEMBLY_MEASURE'):
                t=Path(target)
                for f,b in [('resident.bin',resident),('root.bin',ov),('ui.bin',ui)]: (t/f).write_bytes(b)
            return
        assert slack>=4,'Compiled candidate leaves too little room for ZX81 entry'
        out=HERE/'rebuilt';out.mkdir(exist_ok=True)
        for f,b in ((name,image),(f'{STEM}.bin',resident),('arena-reference.bin',ov),(f'{STEM}.labels.json',(json.dumps(labels,indent=2)+'\n').encode('ascii')),('build.json',(json.dumps(layout,indent=2)+'\n').encode('ascii'))):
            (out/f).write_bytes(b)
        if ui:(out/'ui-reference.bin').write_bytes(ui)

if __name__=='__main__':main()
