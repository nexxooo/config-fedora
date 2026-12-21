# PPTX Generation & Native Click-Reveal Guide

Use this reference **only** when the user explicitly requests a `.pptx` file instead of the default interactive HTML deck.

## Styling Setup (`python-pptx`)
* Slide size: widescreen 16:9 (`Inches(13.333)` × `Inches(7.5)`).
* Exact RGB colors:
  * `BG = RGBColor(0xF0, 0xF0, 0xF0)` — set solid slide background on every slide.
  * `INK = RGBColor(0x16, 0x16, 0x16)`
  * `MUTED = RGBColor(0xC2, 0xC2, 0xC2)`
* Fonts:
  * Display titles & big numbers: `Bricolage Grotesque` (Bold/ExtraBold for headlines, Regular for large indices & prefixes).
  * Body/labels/tables: `Heebo`.
  * **Important fallback guard**: Give every text box generous width (+15% margin) and keep `word_wrap = True` only for multi-word lines so a single headline word never splits mid-word if the viewer lacks `Bricolage Grotesque` installed locally. Remind the user to install `Bricolage Grotesque` & `Heebo` from Google Fonts for pixel-exact PowerPoint rendering.

## Adding Native On-Click Animations (`Appear` / `Fade`)
`python-pptx` does not expose a high-level animation API, so append a `<p:timing>` block to `slide._element` referencing the target shape IDs (`shape.shape_id`) in reveal order.

```python
from lxml import etree

P_NS = "http://schemas.openxmlformats.org/presentationml/2006/main"

def add_click_appear_sequence(slide, shape_groups):
    """
    shape_groups: list of lists of python-pptx shapes.
    Each inner list appears together on one click (Next / Space / Arrow).
    """
    if not shape_groups:
        return

    nid = 2
    par_nodes = []
    for step_idx, group in enumerate(shape_groups):
        anim_effects = []
        for idx, shp in enumerate(group):
            spid = str(shp.shape_id)
            delay = "0" if idx == 0 else "0"
            anim_effects.append(f"""
              <p:par>
                <p:cTn id="{nid}" presetID="10" presetClass="entr" presetSubtype="0" fill="hold" grpId="0" nodeType="{'clickEffect' if idx == 0 else 'withEffect'}">
                  <p:stCondLst><p:cond delay="{delay}"/></p:stCondLst>
                  <p:childTnLst>
                    <p:set>
                      <p:cBhvr>
                        <p:cTn id="{nid+1}" dur="1" fill="hold">
                          <p:stCondLst><p:cond delay="0"/></p:stCondLst>
                        </p:cTn>
                        <p:tgtEl><p:spTgt spid="{spid}"/></p:tgtEl>
                        <p:attrNameLst><p:attrName>style.visibility</p:attrName></p:attrNameLst>
                      </p:cBhvr>
                      <p:to><p:strVal val="visible"/></p:to>
                    </p:set>
                    <p:animEffect transition="in" filter="fade">
                      <p:cBhvr>
                        <p:cTn id="{nid+2}" dur="280"/>
                        <p:tgtEl><p:spTgt spid="{spid}"/></p:tgtEl>
                      </p:cBhvr>
                    </p:animEffect>
                  </p:childTnLst>
                </p:cTn>
              </p:par>
            """)
            nid += 3

        par_nodes.append(f"""
          <p:par>
            <p:cTn id="{nid}" fill="hold">
              <p:stCondLst><p:cond delay="indefinite"/></p:stCondLst>
              <p:childTnLst>
                <p:par>
                  <p:cTn id="{nid+1}" fill="hold">
                    <p:stCondLst><p:cond delay="0"/></p:stCondLst>
                    <p:childTnLst>{''.join(anim_effects)}</p:childTnLst>
                  </p:cTn>
                </p:par>
              </p:childTnLst>
            </p:cTn>
          </p:par>
        """)
        nid += 2

    timing_xml = f"""
    <p:timing xmlns:p="{P_NS}">
      <p:tnLst>
        <p:par>
          <p:cTn id="1" dur="indefinite" restart="never" nodeType="tmRoot">
            <p:childTnLst>
              <p:seq concurrent="1" nextAc="seek">
                <p:cTn id="{nid}" dur="indefinite" nodeType="mainSeq">
                  <p:childTnLst>{''.join(par_nodes)}</p:childTnLst>
                </p:cTn>
                <p:prevCondLst><p:cond evt="onPrev" delay="0"><p:tgtEl><p:sldTgt/></p:tgtEl></p:cond></p:prevCondLst>
                <p:nextCondLst><p:cond evt="onNext" delay="0"><p:tgtEl><p:sldTgt/></p:tgtEl></p:cond></p:nextCondLst>
              </p:seq>
            </p:childTnLst>
          </p:cTn>
        </p:par>
      </p:tnLst>
    </p:timing>
    """
    slide._element.append(etree.fromstring(timing_xml))
```

## Verification
* Convert to PDF + PNGs via LibreOffice (`soffice --headless --convert-to pdf`) + `pdftoppm -png` and inspect rendered slides to verify zero text overflow, zero element collision, and strict adherence to the monochrome `#F0F0F0` / `#161616` / `#C2C2C2` aesthetic.
* Put spoken context in `slide.notes_slide.notes_text_frame.text` instead of on the slide canvas.
