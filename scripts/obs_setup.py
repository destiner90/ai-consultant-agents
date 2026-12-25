#!/usr/bin/env python3
"""OBS를 Roblox 쇼츠 촬영용으로 자동 설정한다 (OBS WebSocket 사용). roblox_setup.ps1이 부른다.

  python scripts/obs_setup.py [--record-dir D:/ShortsRec]

- 장면 "Roblox Shorts"를 만들고 현재 장면으로 정한다
- Roblox Studio 창 캡처 소스를 추가하고 화면 크기에 맞춘다 (Studio가 켜져 있어야 창을 찾는다)
- 녹화 형식 mp4, 녹화 폴더 지정(선택)
게임 화면만 잘라 내는 일은 하지 않는다: roblox_shoot.py가 녹화의 검은 화면으로 게임 화면 위치를 스스로 찾는다.
"""
import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RCFG = json.loads((ROOT / "config/shorts.json").read_text(encoding="utf-8")).get("roblox", {})
SCENE = "Roblox Shorts"
SOURCE = "Roblox Studio"


def client():
    import logging
    import obsws_python as obs
    logging.getLogger("obsws_python").setLevel(logging.CRITICAL)
    pw = os.environ.get(RCFG.get("obs_password_env", "OBS_WS_PASSWORD"), "")
    return obs.ReqClient(host=RCFG.get("obs_host", "localhost"), port=int(RCFG.get("obs_port", 4455)), password=pw, timeout=5)


def req(cl, name, data=None):
    return cl.send(name, data or {}, raw=True)


def main(argv):
    import time
    cl = None
    for _ in range(10):  # OBS가 막 켜졌으면 WebSocket이 열릴 때까지 최대 30초 기다린다
        try:
            cl = client()
            break
        except Exception as e:  # noqa: BLE001
            err = e
            time.sleep(3)
    if cl is None:
        e = err
        print(f"✗ OBS에 연결하지 못했습니다: {e}")
        print("  OBS가 켜져 있는지, 도구 > WebSocket 서버 설정에서 '사용'이 체크돼 있는지 확인하세요.")
        return 1
    scenes = [s["sceneName"] for s in req(cl, "GetSceneList")["scenes"]]
    if SCENE not in scenes:
        req(cl, "CreateScene", {"sceneName": SCENE})
    req(cl, "SetCurrentProgramScene", {"sceneName": SCENE})
    print(f"✓ 장면: {SCENE}")

    inputs = [i["inputName"] for i in req(cl, "GetInputList")["inputs"]]
    if SOURCE not in inputs:
        req(cl, "CreateInput", {"sceneName": SCENE, "inputName": SOURCE, "inputKind": "window_capture",
                                "inputSettings": {"capture_cursor": False}, "sceneItemEnabled": True})
    items = req(cl, "GetInputPropertiesListPropertyItems", {"inputName": SOURCE, "propertyName": "window"})["propertyItems"]
    studio = [i for i in items if "robloxstudio" in str(i.get("itemValue", "")).lower()]
    # 설정 창·팝업이 아니라 장소가 열린 메인 창("<장소 이름> - Roblox Studio")을 고른다
    studio.sort(key=lambda i: (" - Roblox Studio" not in str(i.get("itemName", "")),
                               "shorts-studio" not in str(i.get("itemName", "")).lower()))
    if studio:
        for i in studio:
            print("   찾은 Studio 창:", i.get("itemName"))
        # priority 0 = 창 제목으로 찾기 (같은 프로그램의 다른 창으로 넘어가지 않게)
        req(cl, "SetInputSettings", {"inputName": SOURCE, "inputSettings": {"window": studio[0]["itemValue"],
                                                                         "priority": 0, "capture_cursor": False}})
        print(f"✓ 창 캡처: {studio[0]['itemName']}")
    else:
        print("! Roblox Studio 창을 찾지 못했습니다. Studio를 켠 뒤 이 스크립트를 다시 실행하세요.")

    video = req(cl, "GetVideoSettings")
    item_id = req(cl, "GetSceneItemId", {"sceneName": SCENE, "sourceName": SOURCE})["sceneItemId"]
    req(cl, "SetSceneItemTransform", {"sceneName": SCENE, "sceneItemId": item_id, "sceneItemTransform": {
        "positionX": 0, "positionY": 0, "boundsType": "OBS_BOUNDS_SCALE_INNER", "boundsAlignment": 0,
        "boundsWidth": video["baseWidth"], "boundsHeight": video["baseHeight"]}})
    print(f"✓ 화면 맞춤: {video['baseWidth']}x{video['baseHeight']}")

    for cat in ("SimpleOutput", "AdvOut"):
        req(cl, "SetProfileParameter", {"parameterCategory": cat, "parameterName": "RecFormat2", "parameterValue": "mp4"})
    print("✓ 녹화 형식: mp4")
    if "--record-dir" in argv:
        d = Path(argv[argv.index("--record-dir") + 1])
        d.mkdir(parents=True, exist_ok=True)
        try:
            req(cl, "SetRecordDirectory", {"recordDirectory": str(d)})
            print(f"✓ 녹화 폴더: {d}")
        except Exception as e:  # noqa: BLE001
            print(f"! 녹화 폴더를 바꾸지 못했습니다(OBS 30.2 이상 필요): {e}")
    print("OBS 설정 완료")
    return 0 if studio else 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
