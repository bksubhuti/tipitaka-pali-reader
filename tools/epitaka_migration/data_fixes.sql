-- Corrections to the shipped tpr_extension.db and tipitaka_pali.db, made when
-- a database release is built (since version 64). Each one was a fault the app
-- patched or coped with in code; see lib/services/database/data_patches.dart.
-- Every statement is safe to run again.
--
--   sqlite3 tipitaka_pali.db "ATTACH 'tpr_extension.db' AS ext" ".read data_fixes.sql"

-- Page 1 of the second volume of five split books was broken at paragraph 1,
-- the start of the first volume, so it held the whole first volume (the Play
-- ANRs). Each second volume begins at its "Namo tassa" line.
UPDATE ext.page_break SET para_id = 1181, line_id = 1, word_index = 0
  WHERE tpr_book = 'annya_vi_08' AND tpr_page = 1 AND book_id = 'Vin-alaṅke' AND para_id = 1;
UPDATE ext.page_break SET para_id = 2417, line_id = 1, word_index = 0
  WHERE tpr_book = 'annya_vi_11' AND tpr_page = 1 AND book_id = 'Vin-vn-t' AND para_id = 1;
UPDATE ext.page_break SET para_id = 2059, line_id = 1, word_index = 0
  WHERE tpr_book = 'attha_ku_02_02' AND tpr_page = 1 AND book_id = 'Dhp-a' AND para_id = 1;
UPDATE ext.page_break SET para_id = 1157, line_id = 1, word_index = 0
  WHERE tpr_book = 'attha_ku_05_02' AND tpr_page = 1 AND book_id = 'Pj-ii' AND para_id = 1;
UPDATE ext.page_break SET para_id = 1415, line_id = 1, word_index = 0
  WHERE tpr_book = 'attha_ku_18_02' AND tpr_page = 1 AND book_id = 'Paṭis-a' AND para_id = 1;

-- Two pages starting at one place: the earlier is a stray (tika_sa_05 page 32
-- before its first page, 393; tika_ma_04 page 170 before 211) or a printed
-- page ePitaka has no text for. Both showed the same text. The earlier goes;
-- its number is then skipped, as VRI skips pages.
DELETE FROM ext.page_break WHERE rowid IN (
  SELECT a.rowid FROM ext.page_break a JOIN ext.page_break b
    ON b.tpr_book = a.tpr_book AND b.book_id = a.book_id
   AND b.para_id = a.para_id AND b.line_id = a.line_id
   AND b.word_index = a.word_index AND b.tpr_page > a.tpr_page);

-- The index the contents of later volumes look the first break up by (#345).
-- Shipped, so the app no longer builds it at startup.
CREATE INDEX IF NOT EXISTS ext.idx_break_pos ON page_break(book_id, para_id, line_id);

-- Each book's page range as its pages are, not as the old page text had it
-- (attha_vi_01_01 ends on 346, not 345; tika_sa_05 starts at 393).
UPDATE books SET
  firstpage = (SELECT min(tpr_page) FROM ext.page_break WHERE tpr_book = books.id),
  lastpage  = (SELECT max(tpr_page) FROM ext.page_break WHERE tpr_book = books.id),
  pagecount = (SELECT count(*) FROM ext.page_break WHERE tpr_book = books.id)
WHERE id IN (SELECT tpr_book FROM ext.page_break)
  AND (firstpage IS NOT (SELECT min(tpr_page) FROM ext.page_break WHERE tpr_book = books.id)
    OR lastpage IS NOT (SELECT max(tpr_page) FROM ext.page_break WHERE tpr_book = books.id)
    OR pagecount IS NOT (SELECT count(*) FROM ext.page_break WHERE tpr_book = books.id));
