import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/mail/mail_data.dart';
import 'package:maicenta/features/workspace/pane_resize_handle.dart';

void main() {
  MailPaneWidths fit(
    double folder,
    double list, {
    double available = 1440,
    bool folderPane = true,
    bool readingPane = true,
  }) => fitPaneWidths(
    MailPaneWidths(folderPane: folder, messageList: list),
    available: available,
    folderPane: folderPane,
    readingPane: readingPane,
  );

  test('wanted widths are kept when they fit', () {
    final widths = fit(300, 500);
    expect(widths.folderPane, 300);
    expect(widths.messageList, 500);
  });

  test('each pane stays within its limits', () {
    final tiny = fit(10, 10);
    expect(tiny.folderPane, PaneLimits.minFolderPane);
    expect(tiny.messageList, PaneLimits.minMessageList);
    final huge = fit(5000, 5000, available: 4000);
    expect(huge.folderPane, PaneLimits.maxFolderPane);
    expect(huge.messageList, PaneLimits.maxMessageList);
  });

  test('the reading pane keeps its minimum in a narrow window', () {
    const available = 1000.0;
    final widths = fit(400, 900, available: available);
    final reading =
        available -
        widths.folderPane -
        widths.messageList -
        2 * PaneResizeHandle.width;
    expect(reading, closeTo(PaneLimits.minReadingPane, 0.001));
    expect(widths.folderPane, 400);
  });

  test('without the reading pane only the limits apply', () {
    final widths = fit(244, 900, available: 1000, readingPane: false);
    expect(widths.messageList, 1000 - 244 - PaneResizeHandle.width);
  });

  test('a hidden folder pane takes no width', () {
    expect(fit(300, 400, folderPane: false).folderPane, 0);
  });
}
