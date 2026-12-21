import argparse
import csv
import json
import re
import uuid
import zipfile
from decimal import Decimal, InvalidOperation, ROUND_HALF_UP
from pathlib import Path, PurePosixPath
from xml.etree import ElementTree


CATEGORY_IDS = {
    "vus": "00000000-0000-4000-8000-000000000002",
    "armatura": "00000000-0000-4000-8000-000000000003",
    "rails": "00000000-0000-4000-8000-000000000004",
    "beam": "00000000-0000-4000-8000-000000000005",
    "fittings": "00000000-0000-4000-8000-000000000006",
    "special-pipes": "00000000-0000-4000-8000-000000000007",
    "small-pipes": "00000000-0000-4000-8000-000000000008",
    "industrial": "00000000-0000-4000-8000-000000000009",
    "shpunt": "00000000-0000-4000-8000-000000000010",
    "supports": "00000000-0000-4000-8000-000000000011",
    "electric-pipes": "00000000-0000-4000-8000-000000000012",
    "used-pipes": "00000000-0000-4000-8000-000000000013",
}

NAMESPACE = uuid.UUID("4b0d1a70-4cf3-4f98-93f5-b34d146f7801")
MONEY = Decimal("0.01")


def stable_id(value):
    return str(uuid.uuid5(NAMESPACE, value))


def text(value):
    return str(value).strip() if value is not None else ""


def decimal_value(value):
    value = text(value).replace("\u00a0", "").replace(" ", "").replace(",", ".")
    if not value or value in {"—", "-"}:
        return None
    try:
        return Decimal(value)
    except InvalidOperation:
        return None


def money_value(value):
    number = decimal_value(value)
    return format(number.quantize(MONEY, rounding=ROUND_HALF_UP), "f") if number is not None else None


def numeric_attribute(value):
    number = decimal_value(value)
    return float(number) if number is not None else None


def put_attribute(target, key, value, numeric=False):
    converted = numeric_attribute(value) if numeric else text(value)
    if converted is not None and converted != "":
        target[key] = converted


def make_item(category_id, source_key, source_kind, source_file, name, unit, attributes, prices):
    return {
        "id": stable_id(f"item:{source_key}"),
        "categoryId": category_id,
        "sourceKey": source_key,
        "sourceKind": source_kind,
        "sourceFile": source_file,
        "name": name,
        "unit": unit or None,
        "attributes": attributes,
        "prices": prices,
    }


def make_price(
    source_key,
    unit,
    amount,
    currency="BYN",
    amount_with_vat=None,
    amount_without_vat=None,
    minimum=None,
    maximum=None,
):
    amount = money_value(amount)
    if amount is None:
        return None
    return {
        "id": stable_id(f"price:{source_key}"),
        "sourceKey": source_key,
        "unit": unit,
        "currency": currency,
        "amount": amount,
        "amountWithVat": money_value(amount_with_vat),
        "amountWithoutVat": money_value(amount_without_vat),
        "minAmount": money_value(minimum),
        "maxAmount": money_value(maximum),
    }


def price_rows(row, source_key, base_unit, mapping):
    prices = []
    ton = mapping.get("priceTon")
    vat = mapping.get("priceVat")
    no_vat = mapping.get("priceNoVat")
    min_ton = mapping.get("minPrice")
    max_ton = mapping.get("maxPrice")
    if text(row.get(ton)) or text(row.get(vat)):
        price = make_price(
            f"{source_key}:ton",
            "т",
            row.get(ton) or row.get(vat),
            amount_with_vat=row.get(vat),
            amount_without_vat=row.get(no_vat),
            minimum=row.get(min_ton),
            maximum=row.get(max_ton),
        )
        if price:
            prices.append(price)

    meter = mapping.get("priceMeter")
    if text(row.get(meter)):
        price = make_price(f"{source_key}:meter", "м", row.get(meter))
        if price:
            prices.append(price)

    each = mapping.get("priceEach")
    if text(row.get(each)):
        price = make_price(f"{source_key}:each", base_unit or "шт.", row.get(each))
        if price:
            prices.append(price)
    return prices


def csv_source(root, filename, category_id, delimiter, columns, valid_row):
    path = root / filename
    result = []
    with path.open(encoding="utf-8-sig", newline="") as stream:
        rows = csv.DictReader(stream, delimiter=delimiter)
        for line, row in enumerate(rows, start=2):
            name = text(row.get(columns["name"]))
            if not name or not valid_row(row, columns):
                continue
            source_key = f"media/prices/{filename}:{line}"
            attributes = {"sourceUrl": f"https://www.agatgroup.by/media/prices/{filename}"}
            for output, column in columns.items():
                if output in {"name", "unit", "priceTon", "priceMeter", "priceEach", "priceVat", "priceNoVat", "minPrice", "maxPrice"}:
                    continue
                raw = text(row.get(column))
                if not raw:
                    continue
                if output in {"diameterMm", "wallThicknessMm", "weightKgPerM"}:
                    put_attribute(attributes, output, raw, numeric=True)
                else:
                    attributes[output] = raw
            unit = text(row.get(columns.get("unit", ""))) or None
            prices = price_rows(row, source_key, unit, columns)
            result.append(
                make_item(
                    category_id,
                    source_key,
                    "PRICE_LIST",
                    f"media/prices/{filename}",
                    name,
                    unit,
                    attributes,
                    prices,
                )
            )
    return result


def read_xlsx_rows(path):
    namespace = {
        "m": "http://schemas.openxmlformats.org/spreadsheetml/2006/main",
        "r": "http://schemas.openxmlformats.org/officeDocument/2006/relationships",
    }
    with zipfile.ZipFile(path) as archive:
        workbook = ElementTree.fromstring(archive.read("xl/workbook.xml"))
        relationships = ElementTree.fromstring(archive.read("xl/_rels/workbook.xml.rels"))
        relation_map = {relation.attrib["Id"]: relation.attrib["Target"] for relation in relationships}
        sheet = workbook.find("m:sheets/m:sheet", namespace)
        if sheet is None:
            raise ValueError(f"No worksheet found in {path}")
        target = relation_map[sheet.attrib[f"{{{namespace['r']}}}id"]]
        sheet_path = str(PurePosixPath("xl") / target) if not target.startswith("/") else target.lstrip("/")
        shared_strings = []
        if "xl/sharedStrings.xml" in archive.namelist():
            strings_root = ElementTree.fromstring(archive.read("xl/sharedStrings.xml"))
            shared_strings = [
                "".join(node.text or "" for node in entry.findall(".//m:t", namespace))
                for entry in strings_root.findall("m:si", namespace)
            ]
        root = ElementTree.fromstring(archive.read(sheet_path))
        rows = []
        for row in root.findall(".//m:sheetData/m:row", namespace):
            values = []
            for cell in row.findall("m:c", namespace):
                value = cell.find("m:v", namespace)
                if cell.attrib.get("t") == "inlineStr":
                    values.append("".join(node.text or "" for node in cell.findall(".//m:t", namespace)))
                elif value is None:
                    values.append("")
                elif cell.attrib.get("t") == "s":
                    values.append(shared_strings[int(value.text or "0")])
                else:
                    values.append(value.text or "")
            rows.append(values)
        return rows


def import_shpunt(root):
    rows = read_xlsx_rows(root / "shpunt.xlsx")
    if not rows:
        return []
    headers = [text(value) for value in rows[0]]
    indexes = {header: index for index, header in enumerate(headers)}
    imported = []
    for line, values in enumerate(rows[1:], start=2):
        row = {header: values[index] if index < len(values) else "" for header, index in indexes.items()}
        category = text(row.get("Категория"))
        name = text(row.get("Наименование позиции"))
        if not category or not name:
            continue
        source_key = f"media/prices/shpunt.xlsx:{line}"
        attributes = {
            "sourceUrl": "https://www.agatgroup.by/media/prices/shpunt.xlsx",
            "productGroup": category,
        }
        image = text(row.get("Фото"))
        if image:
            attributes["imageUrl"] = image
        unit = text(row.get("Ед. изм."))
        prices = []
        for currency, column in (("BYN", "Цена (BYN) от"), ("RUB", "Цена (RUB) от")):
            price = make_price(
                f"{source_key}:{currency.lower()}",
                unit or "т",
                row.get(column),
                currency=currency,
            )
            if price:
                prices.append(price)
        imported.append(
            make_item(
                CATEGORY_IDS["shpunt"],
                source_key,
                "PRICE_LIST",
                "media/prices/shpunt.xlsx",
                name,
                unit,
                attributes,
                prices,
            )
        )
    return imported


def reference(category, page, code, name, attributes):
    source_key = f"website:{page}:{code}"
    return make_item(
        CATEGORY_IDS[category],
        source_key,
        "SITE_REFERENCE",
        f"https://www.agatgroup.by/metalloprokat/{page}",
        name,
        None,
        {"referenceOnly": True, **attributes},
        [],
    )


def website_references():
    rows = []
    balka = "balka"
    for code, name, marking, height, steel, standard, use in [
        ("B", "Нормальные двутавры", "10Б1–70Б2", "100–700 мм", "Ст3сп, 09Г2С, С345", "ГОСТ Р 57837-2017; ГОСТ 27772", "Перекрытия и колонны решётчатых конструкций"),
        ("SH", "Широкополочные двутавры", "20Ш1–70Ш2", "200–700 мм", "Ст3сп, 09Г2С, С355", "ГОСТ Р 57837-2017; СТБ EN 10025", "Большие пролёты и подкрановые эстакады"),
        ("K", "Колонные двутавры", "20К1–40К5", "200–400 мм", "09Г2С, С345, С355", "ГОСТ Р 57837-2017; ГОСТ 27772", "Колонны зданий и опоры мостов"),
        ("M", "Мостовые и специальные двутавры", "18М–45М", "180–450 мм", "09Г2С, 15ХСНД, Ст3сп", "ГОСТ 19425-74", "Кран-балки и мосты"),
        ("S", "Специальные строительные двутавры", "14С–36С", "140–360 мм", "09Г2С, Ст3сп", "ГОСТ 19425-74", "Шахтные стволы и подпорные стены"),
        ("U", "Двутавры с уклоном внутренних граней полок", "№ 10–60", "100–600 мм", "Ст3сп, 09Г2С", "ГОСТ 8239-89", "Фермы и балки общего назначения"),
    ]:
        rows.append(reference("beam", balka, code, f"Двутавр серии {code}", {
            "series": code, "markingRange": marking, "profileHeight": height,
            "steelGrades": steel, "standard": standard, "application": use,
        }))

    page = "fasonnyj-prokat"
    for code, name, size, material, standard, use in [
        ("pipe-fittings", "Отводы, тройники, переходы, фланцы и заглушки", "Ду 15–1420 мм", "Ст20, 09Г2С, 12Х18Н10Т", "ГОСТ 17375-2001; ГОСТ 17378; ГОСТ 12820", "Повороты, ответвления и соединения трубопроводов"),
        ("tee-profile", "Тавровый стальной профиль", "Высота 20–100 мм", "Ст3сп, 09Г2С", "ГОСТ Р 58965-2020", "Фермы, перекрытия и металлоконструкции"),
        ("bulb-flat", "Полособульбовый судостроительный профиль", "Номера 5–24", "Ст3сп, 09Г2С и специальные стали", "ГОСТ 21937-76; ГОСТ 535-2005", "Рёбра жёсткости корпусов и надстроек судов"),
        ("steel-strip", "Стальная полоса", "Ширина 10–200 мм; толщина 3–20 мм", "Ст3пс/сп, 09Г2С", "ГОСТ 103-2006; ГОСТ 9.307 для цинкового покрытия", "Металлоконструкции и закладные детали"),
    ]:
        rows.append(reference("fittings", page, code, name, {
            "sizeRange": size, "materialGrades": material, "standard": standard, "application": use,
        }))

    page = "spetstruby"
    for code, name, sizes, material, standard, use in [
        ("vus-cpp", "Стальные трубы с ВУС- или ЦПП-изоляцией", "Наружный диаметр 57–2520 мм", "Ст3сп, 09Г2С, Ст20", "ГОСТ 9.602-2016; ТУ изготовителя", "Подземные трубопроводы"),
        ("ppu", "Трубы ППУ и ПИ", "Диаметр 32–1420 мм", "Ст20, 09Г2С; оболочка ПЭ или оцинкованная сталь", "СТБ 2252-2012; ГОСТ 30732-2020", "Тепловые сети"),
        ("drill-casing", "Бурильные, обсадные трубы и НКТ", "Наружный диаметр 60,3–508 мм", "Группы прочности Д, К, Е, Л, М", "ГОСТ Р 50278; ГОСТ 632-80; ГОСТ 633-80", "Бурение и эксплуатация скважин"),
        ("cast-iron", "Чугунные трубы ВЧШГ, ЧК и SML", "Условный проход 50–1000 мм", "Высокопрочный чугун и другие исполнения", "ГОСТ ISO 2531; ГОСТ 9583-75; ГОСТ 6942", "Водоснабжение, канализация и пожаротушение"),
        ("polymer", "ПНД и полимерные гофрированные трубы", "Наружный диаметр 16–1200 мм", "ПЭ 80, ПЭ 100, полипропилен", "ГОСТ 18599-2001; ГОСТ Р 54475", "Водопроводы, кабельные каналы и ливневая канализация"),
    ]:
        rows.append(reference("special-pipes", page, code, name, {
            "sizeRange": sizes, "materialGrades": material, "standard": standard, "application": use,
        }))

    page = "malyj-trubnyj-prokat"
    for code, name, sizes, steel, standard, use in [
        ("vgp", "Трубы ВГП и оцинкованные ВГП", "Ду 6–150 мм; лёгкие, обыкновенные и усиленные стенки", "Ст1кп, Ст2пс, Ст3сп/пс", "ГОСТ 3262-75", "Водопроводы, отопление и газораспределительные сети"),
        ("seamless", "Бесшовные горячедеформированные и холоднодеформированные трубы", "Диаметр 6–550 мм; стенка 1–75 мм", "Ст10, Ст20, 09Г2С, 45, 15Х5М", "ГОСТ 8732-78; ГОСТ 8734-75", "Гидросистемы и ответственное оборудование"),
        ("boiler", "Котельные бесшовные трубы", "Диаметр 10–530 мм; высокие и сверхвысокие давления", "20-ПВ, 12Х1МФ, 15Х1М1Ф", "ТУ 14-3Р-55-2001; ТУ 14-3-190-2004", "Котельные трубопроводы и коллекторы"),
    ]:
        rows.append(reference("small-pipes", page, code, name, {
            "sizeRange": sizes, "steelGrades": steel, "standard": standard, "application": use,
        }))

    page = "promyshlennoe-i-b-u-syrjo"
    for code, name, specs, material, standard, use in [
        ("sandwich", "Сэндвич-панели", "Наполнители: МВ, ППУ, ПИР; лист 0,5–0,7 мм", "Оцинкованный окрашенный лист", "ГОСТ 32603-2012; СТБ 1718-2007", "Быстровозводимые здания и склады"),
        ("shot", "Техническая дробь", "Фракции 0,3–3,6 мм", "Стальная или чугунная: ДСЛ/ДЧЛ, ДСК/ДЧК", "ГОСТ 11964-81", "Дробеструйная очистка и подготовка труб"),
        ("scrap", "Лом металлов и сутунка", "Чёрный лом 3А, 5А, 12А; цветной лом и заготовки", "Сталь, чугун, медь, алюминий", "ГОСТ 2787-75; ГОСТ 1639-2009", "Сырьё для металлургии и заготовка для перекатки"),
    ]:
        rows.append(reference("industrial", page, code, name, {
            "specification": specs, "materialGrades": material, "standard": standard, "application": use,
        }))
    rows.append(reference("used-pipes", page, "used-pipes", "Труба б/у круглая или профильная", {
        "sizeRange": "Диаметр 159–1420 мм",
        "steelGrades": "Ст3сп, Ст20, 09Г2С, 17Г1С",
        "inspection": "Контроль геометрии и коррозии; акт инструментального контроля",
        "application": "Сваи, шпунтовые ограждения, футляры и временные конструкции",
    }))

    page = "skolzyashchie-opory"
    for code, name, construction, application, diameter in [
        ("TP", "Тавровая приварная опора ТП", "Стальной тавр без хомутов", "Для стальных труб без изоляции", "57–159 мм"),
        ("TX", "Тавровая хомутовая опора ТХ", "Тавровая подставка и болтовой хомут", "Крепление без сварки к корпусу трубы", "57–159 мм"),
        ("KP", "Корпусная приварная опора КП", "Штампованный или сварной корпус", "Средние и большие нагрузки", "57–1420 мм"),
        ("KX", "Корпусная хомутовая опора КХ", "Корпус-ложемент и хомуты", "Изолированные системы и газопроводы", "57–630 мм"),
        ("SP", "Швеллерная приварная опора ШП", "Основание из швеллера", "Малые диаметры", "57–82 мм"),
        ("UP", "Угловая приварная опора УП", "Опорные уголки", "Трубы больших диаметров", "1020–1420 мм"),
        ("XB", "Бескорпусная направляющая опора ХБ", "Хомут на строительной балке", "Направляющая фиксация без подъёма трубы", "25–530 мм"),
        ("T13", "Опора Т13", "Серия 4.903-10, выпуск 5; сварной короб", "Теплосети подземной и надземной прокладки", "32–630 мм"),
        ("T14", "Опора Т14", "Серия 4.903-10, выпуск 5; корпус с направляющими хомутами", "Ограничение поперечного смещения", "32–1420 мм"),
        ("T15", "Опора Т15", "Серия 4.903-10, выпуск 5; катковая роликовая опора", "Снижение трения на длинных участках", "194–1420 мм"),
        ("TS623", "Опора ТС-623 / ТС-624", "Серия 5.903-13, выпуск 8; сварной корпус", "Для среды до +450 °C", "32–1420 мм"),
        ("TS625", "Опора ТС-625", "Серия 5.903-13, выпуск 8; корпус с удерживающим хомутом", "Магистрали с возможностью демонтажа", "57–1420 мм"),
        ("PPU", "Опора для ППУ-труб", "ГОСТ 30732-2006; широкий ложемент и массивные хомуты", "Трубы в ППУ-изоляции", "32–1220 мм"),
        ("micro", "Сегментная опора микро, тип А", "Пластиковое кольцо из звеньев", "Прокладка трубы в футляре", "25–150 мм"),
        ("standard", "Сегментная опора стандарт, тип А", "Полимерные сегменты с рёбрами", "Прокладка трубы в футляре", "150–400 мм"),
        ("heavy", "Сегментная опора тяжёлая, тип В", "Композит и сталь; усиленный крепёж", "Прокладка трубы в футляре", "400–3000+ мм"),
    ]:
        rows.append(reference("supports", page, code, name, {
            "construction": construction, "application": application, "diameterRange": diameter,
            "standard": "ОСТ 36-146-88; серии 4.903-10 и 5.903-13",
        }))
    return rows


def build(source_root):
    common = {
        "name": "name",
        "diameterMm": "diameter",
        "wallThicknessMm": "wall",
        "unit": "unit",
        "weightKgPerM": "weight",
        "priceTon": "priceTon",
        "priceMeter": "priceMeter",
        "standard": "gost",
        "steelGrades": "steel",
        "imageUrl": "photo",
        "priceNoVat": "priceNoVat",
        "priceVat": "priceVat",
    }
    numeric_diameter = lambda row, columns: bool(re.fullmatch(
        r"\d+(?:[.,]\d+)?", text(row.get(columns["diameterMm"])).strip()
    ))

    items = []
    items.extend(csv_source(source_root, "armatura.csv", CATEGORY_IDS["armatura"], ",", {
        **common,
    }, lambda row, columns: bool(text(row.get(columns["diameterMm"])))))
    items.extend(csv_source(source_root, "relsy.csv", CATEGORY_IDS["rails"], ",", {
        "name": "name", "unit": "unit", "section": "section", "length": "length",
        "weightKgPerM": "weight", "priceEach": "priceByn", "standard": "gost",
        "steelGrades": "steel", "imageUrl": "photo",
    }, lambda row, columns: bool(text(row.get(columns["section"])))))
    items.extend(csv_source(source_root, "truby-vus.csv", CATEGORY_IDS["vus"], ",", common,
        lambda row, columns: bool(text(row.get(columns["diameterMm"])))))
    items.extend(csv_source(source_root, "estruba.csv", CATEGORY_IDS["electric-pipes"], ",", {
        **common,
        "minPrice": "newPriceMinBYNTon",
        "maxPrice": "newPriceMaxBYNTon",
        "purpose": "purpose",
    }, numeric_diameter))
    esv_columns = {
        "name": "Наименование",
        "diameterMm": "Диаметр/Размер (мм)",
        "wallThicknessMm": "Толщина стенки",
        "unit": "Единица измерения",
        "weightKgPerM": "Вес",
        "priceTon": "Цена за тонну",
        "priceMeter": "Цена за метр",
        "priceEach": "Цена за ед.",
        "standard": "ГОСТ",
        "steelGrades": "Марка стали",
        "imageUrl": "Photo (не заполнять)",
        "priceNoVat": "Цена без НДС",
        "priceVat": "Цена с НДС",
        "minPrice": "Минимальная цена",
        "maxPrice": "Максимальная цена",
        "purpose": "Используется для…",
    }
    items.extend(csv_source(source_root, "truba_esv.csv", CATEGORY_IDS["electric-pipes"], ";", esv_columns, numeric_diameter))
    items.extend(import_shpunt(source_root))
    items.extend(website_references())
    return items


def main():
    parser = argparse.ArgumentParser(description="Normalize AgatGroup metal assortment price sources.")
    parser.add_argument("prices_dir", type=Path, help="Local media/prices directory")
    parser.add_argument(
        "--output",
        type=Path,
        default=Path(__file__).resolve().parents[1] / "prisma" / "seed-data" / "position-assortment.json",
    )
    arguments = parser.parse_args()
    items = build(arguments.prices_dir)
    if not items:
        raise SystemExit("No assortment records found.")
    keys = [item["sourceKey"] for item in items]
    if len(keys) != len(set(keys)):
        raise SystemExit("Duplicate source keys found; import aborted.")
    arguments.output.parent.mkdir(parents=True, exist_ok=True)
    arguments.output.write_text(json.dumps(items, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    price_count = sum(len(item["prices"]) for item in items)
    print(f"Wrote {len(items)} items and {price_count} price rows to {arguments.output}")


if __name__ == "__main__":
    main()
