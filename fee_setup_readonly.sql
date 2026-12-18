-- Read-only: identify students that need class assignments and active fee structures.
SELECT s.grade, count(*) AS students, count(*) FILTER (WHERE s.class_id IS NULL) AS missing_class
FROM public.students s WHERE s.deleted_at IS NULL GROUP BY s.grade ORDER BY s.grade;
SELECT c.id AS class_id, c.grade_name, c.section_name, c.school_id,
 f.id AS structure_id, f.name, f.effective_from, f.effective_to, f.is_active,
 (SELECT sum(i.amount_pkr) FROM public.fee_structure_items i WHERE i.fee_structure_id=f.id AND NOT i.is_optional) AS mandatory_fee_pkr
FROM public.classes c LEFT JOIN public.fee_structures f ON f.class_id=c.id AND f.school_id=c.school_id
ORDER BY c.grade_name,c.section_name,f.effective_from;
