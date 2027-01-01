import 'admin_client.dart';

/// Turns rows copied from a spreadsheet (tabs) or a CSV file (commas) into shop products.
({List<Json> items, List<String> problems}) parseProducts(String text, String merchant) {
  const names = {
    'title': 'title', 'name': 'title', 'product': 'title', //
    'link': 'link', 'url': 'link', 'affiliate link': 'link',
    'brand': 'brand', 'category': 'category', 'price': 'price',
    'image': 'image', 'image url': 'image', 'description': 'description',
    'coupon': 'coupon', 'code': 'coupon', 'rating': 'rating', 'goals': 'goals',
  };
  const stores = {'nutrabay': 'Nutrabay', 'amazon': 'Amazon', 'other': 'Partner'};
  if (text.trim().isEmpty) return (items: const [], problems: const []);
  final rows = _cells(text, text.split('\n').first.contains('\t') ? '\t' : ',');
  final columns = [for (final h in rows.first) names[h.toLowerCase()]];
  if (!columns.contains('title') || !columns.contains('link')) {
    return (items: const [], problems: const ['The first row must be headings, with at least: title, link.']);
  }
  final items = <Json>[], problems = <String>[];
  for (final (i, r) in rows.skip(1).indexed) {
    String? get(String name) {
      final at = columns.indexOf(name);
      return at < 0 || at >= r.length || r[at].isEmpty ? null : r[at];
    }

    bool https(String s) => s.toLowerCase().startsWith('https://');
    final title = get('title'), link = get('link'), image = get('image'), rating = get('rating');
    final stars = rating == null ? null : num.tryParse(rating);
    final problem = title == null
        ? 'no title'
        : title.length > 160
            ? 'the title is longer than 160 letters'
            : link == null || !https(link)
                ? 'the link must start with https://'
                : image != null && !https(image)
                    ? 'the image link must start with https://'
                    : rating != null && (stars == null || stars < 0 || stars > 5)
                        ? 'the rating must be 0 to 5'
                        : null;
    if (problem != null) {
      problems.add('Row ${i + 2}: $problem');
      continue;
    }
    items.add({
      'title': title,
      'destination_url': link,
      'image_url': image,
      'merchant': merchant,
      'partner_name': get('brand') ?? stores[merchant] ?? 'Partner',
      'category': (get('category') ?? 'supplements').toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_'),
      'price_label': get('price'),
      'description': get('description'),
      'coupon_code': get('coupon'),
      'rating': stars,
      'goal_tags': get('goals')?.split(',').map((g) => g.trim().toLowerCase().replaceAll(RegExp(' +'), '_')).join(','),
    });
  }
  return (items: items, problems: problems);
}

/// Cells may be quoted, and a quoted cell may hold the separator, a line break or a doubled quote.
List<List<String>> _cells(String text, String separator) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  void endCell() {
    row.add(cell.toString().trim());
    cell.clear();
  }

  void endRow() {
    endCell();
    if (row.any((v) => v.isNotEmpty)) rows.add(row);
    row = [];
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c != '"') {
        cell.write(c);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (c == '"' && cell.isEmpty) {
      quoted = true;
    } else if (c == separator) {
      endCell();
    } else if (c == '\n') {
      endRow();
    } else if (c != '\r') {
      cell.write(c);
    }
  }
  endRow();
  return rows;
}
