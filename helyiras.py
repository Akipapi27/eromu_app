from datetime import datetime
import json
import os
import shutil


def _clean_str(value) -> str:
    return "" if value is None else str(value).strip()


def _fmt_mtime(path: str) -> str:
    ts = os.path.getmtime(path)
    return datetime.fromtimestamp(ts).strftime('%Y-%m-%d %H:%M:%S')


def _valassz_forras_fajlt(downloads_fajl: str, projekt_fajl: str) -> tuple[str, bool]:
    """
    Visszaadja: (hasznalt_forras_fajl, volt_e_downloads_import).
    A Downloads-ból csak akkor ajánlja fel a behúzást, ha tényleg újabb.
    """
    dl_van = os.path.exists(downloads_fajl)
    pr_van = os.path.exists(projekt_fajl)

    if not dl_van and not pr_van:
        raise FileNotFoundError("Sem a Downloads, sem a projekt assets mappájában nem található eromu_adatbazis.json.")

    if dl_van and not pr_van:
        print("A projektben még nincs JSON, a Downloads-os fájlt használom.")
        return downloads_fajl, True

    if pr_van and not dl_van:
        return projekt_fajl, False

    dl_mtime = os.path.getmtime(downloads_fajl)
    pr_mtime = os.path.getmtime(projekt_fajl)

    # 1 mp tűréshatár a másolási/fájlrendszeri kerekítések miatt
    if dl_mtime > pr_mtime + 1.0:
        print("\n" + "!" * 60)
        print("ÚJABB FÁJL TALÁLHATÓ A LETÖLTÉSEKBEN:")
        print(f"  Downloads : {_fmt_mtime(downloads_fajl)} ({downloads_fajl})")
        print(f"  Projekt   : {_fmt_mtime(projekt_fajl)} ({projekt_fajl})")
        print("!" * 60)
        valasz = input("Behúzzam a Downloads-ból ezt az újabb fájlt a projektbe? (i / n): ").strip().lower()
        if valasz in ['i', 'igen', 'y', 'yes']:
            return downloads_fajl, True
        print("-> Marad a projektben lévő JSON a kiindulási alap.")
        return projekt_fajl, False

    return projekt_fajl, False


def frissites_es_masolas():
    downloads_fajl = os.path.expanduser('~/Downloads/eromu_adatbazis.json')
    backup_mappa = os.path.expanduser('~/Downloads/backups')
    projekt_mappa = os.path.expanduser('~/developer/eromu_app/eromu_app/assets')
    projekt_fajl = os.path.join(projekt_mappa, 'eromu_adatbazis.json')
    gyomlalo_fajl = '/tmp/eromu_gyomlalo.txt'

    try:
        forras_fajl, importalt_dl = _valassz_forras_fajlt(downloads_fajl, projekt_fajl)
    except FileNotFoundError as e:
        print(f"HIBA: {e}")
        return

    with open(forras_fajl, 'r', encoding='utf-8') as f:
        adatok = json.load(f)

    if not isinstance(adatok, list):
        print("HIBA: A JSON gyökérelemének listának kell lennie.")
        return

    cel_prefix = input("Add meg a keresett elosztó/berendezés prefixét (pl. 6DA): ").strip().upper()
    if not cel_prefix or len(cel_prefix) < 2:
        print("HIBA: Túl rövid vagy üres prefixet adtál meg (legalább 2 karakter kell).")
        return

    # 1. Megkeressük, van-e már valamilyen helyszín a prefixhez
    aktualis_helyszin = ""
    for elem in adatok:
        kod = _clean_str(elem.get('kod')).upper()
        eloszto = _clean_str(elem.get('elosztoNev')).upper()
        if kod.startswith(cel_prefix) or eloszto == cel_prefix:
            hely = _clean_str(elem.get('helyszin')) or _clean_str(elem.get('elosztoHelye'))
            if hely:
                aktualis_helyszin = hely
                break

    # 2. Helyszín bekérése / megerősítése
    print("\n" + "-" * 50)
    if aktualis_helyszin:
        print(f"A(z) '{cel_prefix}' prefixhez jelenleg rögzített helyszín: '{aktualis_helyszin}'")
    else:
        print(f"A(z) '{cel_prefix}' prefixhez még NINCS kitöltve helyszín.")
    print("-" * 50)

    uj_helyszin = input("Add meg a helyszínt (Enter = marad a fenti): ").strip()
    cel_helyszin = uj_helyszin if uj_helyszin else aktualis_helyszin

    if not cel_helyszin:
        print("HIBA: Nincs érvényes helyszín megadva, a folyamat megszakítva.")
        return

    # 3. Összes érintett rekord kigyűjtése
    talalatok = []
    for elem in adatok:
        kod = _clean_str(elem.get('kod')).upper()
        eloszto = _clean_str(elem.get('elosztoNev')).upper()
        leagazas = _clean_str(elem.get('leagazasJel')).upper()
        if kod.startswith(cel_prefix) or eloszto.startswith(cel_prefix) or leagazas.startswith(cel_prefix):
            talalatok.append(elem)

    if not talalatok:
        print(f"HIBA: Az adatbázisban semmi sem kezdődik ezzel: '{cel_prefix}'!")
        return

    # 4. Gyomláló fájl létrehozása a /tmp mappában
    with open(gyomlalo_fajl, 'w', encoding='utf-8') as f:
        f.write(f"# Forrás: {forras_fajl} | Prefix: {cel_prefix} | Új helyszín: {cel_helyszin}\n")
        f.write("# Töröld ki azokat a sorokat, amiket NEM akarsz módosítani, majd mentsd el a fájlt!\n")
        f.write("# A sor eleji számot (ID) ne írd át.\n")
        for idx, elem in enumerate(talalatok, start=1):
            kod = _clean_str(elem.get('kod')) or "-"
            eloszto = _clean_str(elem.get('elosztoNev')) or "-"
            leagazas = _clean_str(elem.get('leagazasJel')) or "-"
            hely = _clean_str(elem.get('helyszin')) or "-"
            eh = _clean_str(elem.get('elosztoHelye')) or "-"
            f.write(
                f"{idx} | kod={kod} | eloszto={eloszto} | leag={leagazas} "
                f"| helyszin='{hely}' | elosztoHelye='{eh}'\n"
            )

    print("\n" + "=" * 60)
    print(f"Forrás: {forras_fajl}")
    print(f"Találatok száma: {len(talalatok)} db")
    print(f"A lista kiírva ide: {gyomlalo_fajl}")
    print("Nyisd meg, töröld ki a kihagyandó sorokat, mentsd el,")
    print("majd gyere vissza ide és nyomj Entert.")
    print("=" * 60)
    input("\nEnter a folytatáshoz (vagy Ctrl+C a megszakításhoz)...")

    # 5. Megmaradt sorok visszaolvasása
    megtartott_indexek = set()
    with open(gyomlalo_fajl, 'r', encoding='utf-8') as f:
        for sor in f:
            sor = sor.strip()
            if not sor or sor.startswith('#'):
                continue
            azonosito_str = sor.split('|', 1)[0].strip()
            if azonosito_str.isdigit():
                idx = int(azonosito_str)
                if 1 <= idx <= len(talalatok):
                    megtartott_indexek.add(idx)

    vegleges_elemek = [elem for idx, elem in enumerate(talalatok, start=1) if idx in megtartott_indexek]

    if not vegleges_elemek:
        print("Nem maradt egyetlen elem sem a listában, nem történt módosítás.")
        return

    print("\n" + "=" * 50)
    print("VÉGLEGES MÓDOSÍTÁS:")
    print(f"-> Forrás: '{forras_fajl}'")
    print(f"-> Prefix: '{cel_prefix}'")
    print(f"-> Helyszín: '{cel_helyszin}'")
    print(f"-> Kizárva: {len(talalatok) - len(vegleges_elemek)} db | Módosítva: {len(vegleges_elemek)} db")
    print("=" * 50)

    joovahagyas = input("Biztosan végrehajtod? (i / n): ").strip().lower()
    if joovahagyas not in ['i', 'igen', 'y', 'yes']:
        print("Megszakítva. Nem történt változtatás.")
        return

    # 6. Biztonsági mentés a ~/Downloads/backups/ mappába
    os.makedirs(backup_mappa, exist_ok=True)
    timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
    cimke = "from_downloads" if importalt_dl else "from_project"
    backup_fajl = os.path.join(backup_mappa, f"eromu_adatbazis_{cimke}_{timestamp}.json.bak")
    shutil.copy2(forras_fajl, backup_fajl)
    print(f"Biztonsági mentés: {backup_fajl}")

    # 7. Módosítás
    helyszin_db = 0
    eloszto_helye_db = 0

    for elem in vegleges_elemek:
        kod = _clean_str(elem.get('kod')).upper()
        if kod.startswith(cel_prefix):
            elem['helyszin'] = cel_helyszin
            helyszin_db += 1
        elem['elosztoHelye'] = cel_helyszin
        eloszto_helye_db += 1

    # 8. Mentés a projektbe (és szinkronizálás a Downloads-ba, ha ott is létezik vagy onnan jött)
    os.makedirs(projekt_mappa, exist_ok=True)
    with open(projekt_fajl, 'w', encoding='utf-8') as f:
        json.dump(adatok, f, ensure_ascii=False, indent=4)

    if importalt_dl or os.path.exists(downloads_fajl):
        shutil.copy2(projekt_fajl, downloads_fajl)
        dl_info = f" (szinkronizálva: {downloads_fajl})"
    else:
        dl_info = ""

    print(
        f"Kész! Frissítve: {len(vegleges_elemek)} rekord "
        f"(helyszin: {helyszin_db}, elosztoHelye: {eloszto_helye_db}). "
        f"Mentve: {projekt_fajl}{dl_info}"
    )


if __name__ == '__main__':
    frissites_es_masolas()