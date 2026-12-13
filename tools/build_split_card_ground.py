"""Shared paper layers + six lower blocks, composed by native animation symbols."""
import argparse
import json
from pathlib import Path
from xml.etree import ElementTree as ET

from PIL import Image
from lupa.lua51 import LuaRuntime
from build_art_assets import ROOT, compile_bank, frame, anim
from build_card_pile_art import SOURCE, FRAMES, SCALE, SIZE, project, font
from animation_atlas import validate_animation_archive

OUT=ROOT/'assets_src/spell_cards_composed/v5_thick_split_piles'
BANK='nw_card_piles'
PAGE_SIZE=48
MANIFEST=OUT/'manifest.json'


def read_manifest():
    return json.loads(MANIFEST.read_text(encoding='utf8'))


def make_materials():
    return {name: Image.open(OUT/item['master_768']).convert('RGBA')
            for name,item in read_manifest()['materials'].items()}


def layouts():
    return read_manifest()['layouts']


def place(canvas,picture,offset):
    # Preserve fractional paper steps in master-resolution previews.
    x,y=offset
    canvas.alpha_composite(picture.transform(canvas.size,Image.Transform.AFFINE,
        (1,0,-x*SCALE,0,1,-y*SCALE),Image.Resampling.BICUBIC))

def compose(row,layers,face=None):
    out=Image.new('RGBA',(SIZE,SIZE))
    for symbol,x,y in reversed(row['elements']):
        if symbol=='face':
            picture=project(face if face is not None else FRAMES[row['prefix'][0]],0,0)
        else:picture=layers[symbol]
        place(out,picture,(x,y))
    return out

def compile_piles(tools):
    # The approved layouts include fractional offsets and pre-positioned shadows.
    manifest=read_manifest()
    build=ET.Element('Build',name=BANK)
    clips=ET.Element('Anims')
    images={}
    for name,item in manifest['materials'].items():
        with Image.open(OUT/item['runtime_256']) as im:
            images[name]=im.convert('RGBA').crop(item['bbox_256'])
        frame(build,name,name,images[name].size,item['build_pivot_256'])
    # The runtime overrides this symbol with the selected spell's face.
    frame(build,'face','paper_R',images['paper_R'].size,
          manifest['materials']['paper_R']['build_pivot_256'])
    for row in manifest['layouts']:
        anim(clips,row['key'],BANK,row['elements'])
    compile_bank(BANK,build,clips,images,tools)
    archive=validate_animation_archive(ROOT/'mod/anim'/f'{BANK}.zip')
    manifest.update(runtime_compiled=True,handoff_status='piles_compiled')
    MANIFEST.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    return archive


def compile_ground(tools,albums,classes,codes):
    archives=[compile_piles(tools)]
    ax,ay=read_manifest()['anchor_256']
    for page in sorted({(code-1)//PAGE_SIZE for code in codes.values()}):
        bank='nw_card_faces_'+str(page);build=ET.Element('Build',name=bank);clips=ET.Element('Anims');images={}
        for ident,code in codes.items():
            if (code-1)//PAGE_SIZE!=page:continue
            symbol='face_'+ident
            im=project(albums[ident],0,0).resize((256,256),Image.Resampling.LANCZOS)
            box=im.getbbox()
            images[symbol]=im.crop(box)
            frame(build,symbol,symbol,images[symbol].size,((box[0]+box[2])/2-ax,(box[1]+box[3])/2-ay))
            anim(clips,'card_'+str(code),bank,[(symbol,0,0)])
        compile_bank(bank,build,clips,images,tools)
        archives.append(validate_animation_archive(ROOT/'mod/anim'/f'{bank}.zip'))
        print('compiled shared face page',page,flush=True)
    manifest=read_manifest()
    manifest.update(runtime_compiled=True,face_pages=len(archives)-1,spell_faces=len(codes))
    MANIFEST.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    return archives

def main():
    parser=argparse.ArgumentParser()
    mode=parser.add_mutually_exclusive_group()
    mode.add_argument('--art-only',action='store_true',help='Refresh runtime PNGs from approved masters')
    mode.add_argument('--piles-only',action='store_true',help='Keep existing face pages')
    parser.add_argument('--tools',type=Path,default=Path("E:/SteamLibrary/steamapps/common/Don't Starve Mod Tools/mod_tools"))
    args=parser.parse_args()
    if args.art_only:
        manifest=read_manifest()
        for name,im in make_materials().items():
            im.resize((256,256),Image.Resampling.LANCZOS).save(OUT/manifest['materials'][name]['runtime_256'])
        print(OUT)
        return
    path=ROOT/'test_reports/card_resources.json'
    report=json.loads(path.read_text(encoding='utf8'))
    if args.piles_only:
        archives=[compile_piles(args.tools)]+[a for a in report['archives'] if a['build']!=BANK]
    else:
        archives=compile_all(args.tools)
    report.update(archives=archives,**shared_counts())
    path.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print('Compiled shared piles' if args.piles_only else 'Compiled shared piles and face pages')


def shared_counts():
    data=read_manifest()
    return dict(shared_paper_assets=data['paper_assets'],shared_shadow_assets=data['shadow_assets'],
                shared_pile_layouts=len(data['layouts']))


def compile_all(tools):
    from compose_spell_cards import fitted_subject,prepare_frames
    vm=LuaRuntime(unpack_returned_tuples=True)
    vm.globals().package.path=(ROOT/'mod/scripts/?.lua').as_posix()+';'+vm.globals().package.path
    cards=vm.eval('require("nw/cards")');visual=vm.eval('require("nw/card_visuals")')
    codes={ident: code for ident, code in cards.codes.items() if not visual.cards[ident].art_id}
    frames=prepare_frames();albums={};classes={}
    for ident in codes:
        classes[ident]=visual.cards[ident].primary_class
        path=SOURCE/'album'/f'{ident}.png'
        if path.exists():albums[ident]=Image.open(path).convert('RGBA')
        else:
            kind=classes[ident]
            art,_=fitted_subject(ROOT/'assets_src/art_v1/originals'/f'{ident}.png',frames[kind][3],False)
            im=frames[kind][1].copy();im.alpha_composite(art);im.alpha_composite(frames[kind][2]);albums[ident]=im
    return compile_ground(tools,albums,classes,codes)


if __name__=='__main__':main()
