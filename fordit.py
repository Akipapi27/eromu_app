import re
import subprocess
import shutil
import os

MAIN_DART_PATH = os.path.join("lib", "main.dart")
VERSION_PATTERN = re.compile(r"const String kAppVersion = '([^']+)';")


def aktualis_verzio_kiolvasasa(main_dart_path=MAIN_DART_PATH):
    if not os.path.exists(main_dart_path):
        return None
    with open(main_dart_path, "r", encoding="utf-8") as f:
        tartalom = f.read()
    talalat = VERSION_PATTERN.search(tartalom)
    return talalat.group(1) if talalat else None


def verzio_bekerese_es_mentese(main_dart_path=MAIN_DART_PATH):
    if not os.path.exists(main_dart_path):
        raise FileNotFoundError(f"Nem található a {main_dart_path} fájl.")

    with open(main_dart_path, "r", encoding="utf-8") as f:
        tartalom = f.read()

    talalat = VERSION_PATTERN.search(tartalom)
    if not talalat:
        raise RuntimeError(
            f"Nem található a `const String kAppVersion = '...'` sor a {main_dart_path} fájlban."
        )

    jelenlegi = talalat.group(1)
    bekert = input(
        f"Új verziószám (jelenlegi: {jelenlegi}, pl. v2.02, Enter = marad): "
    ).strip()

    if not bekert:
        print(f"Verzió változatlan marad: {jelenlegi}")
        return jelenlegi

    if not bekert.startswith("v"):
        bekert = f"v{bekert}"

    uj_tartalom = VERSION_PATTERN.sub(
        f"const String kAppVersion = '{bekert}';", tartalom, count=1
    )

    with open(main_dart_path, "w", encoding="utf-8") as f:
        f.write(uj_tartalom)

    print(f"Verzió frissítve a {main_dart_path} fájlban: {jelenlegi} -> {bekert}")
    return bekert


def flutter_forditas():
    print("--- Flutter Web Build & Gyökérbe másolás ---")
    try:
        verzio_bekerese_es_mentese()

        # 1. Fordítás a helyes base-href-fel (hogy az útvonalak stimmeljenek a GitHub Pages-en)
        subprocess.run([
            "flutter", "build", "web", "--release", "--base-href", "/eromu_app/"
        ], check=True)
        print("\nFlutter build kész.")
        
        source_dir = "build/web"
        
        # 2. Átmásolunk mindent a gyökérbe, KIVÉVE az assets mappát, 
        # mert a te eredeti assets mappád már eleve ott van és sértetlen!
        for item in os.listdir(source_dir):
            if item == "assets":
                continue # Ez védi meg az eredeti assets mappádat a felülírástól/duplikációtól!
                
            s = os.path.join(source_dir, item)
            d = os.path.join(".", item)
            
            # Ne bántsuk a saját szkripteket és forrásmappákat
            if item in [".git", "fordit.py", "githubsync.py", "lib", "web", "android", "ios", "docs"]:
                continue
                
            if os.path.isdir(s):
                if os.path.exists(d):
                    shutil.rmtree(d)
                shutil.copytree(s, d)
            else:
                shutil.copy2(s, d)
                
        # GitHub Pages miatt a .nojekyll fájl a gyökérbe kell
        open(".nojekyll", 'w').close()
        
        print("\nKész! A webes fájlok a gyökérbe kerültek, az eredeti assets mappa teljesen sértetlen maradt.")
        
    except subprocess.CalledProcessError as e:
        print(f"\nHiba történt a fordítás során: {e}")
    except Exception as e:
        print(f"\nHiba történt a verzió frissítése során: {e}")


if __name__ == '__main__':
    flutter_forditas()