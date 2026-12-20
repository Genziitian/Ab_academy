-- Crash course pitch: last 30 days to score 90%. No live doubt sessions.
update public.courses
set highlights = array[
      'Last attempt to score 90% in the last 30 days',
      'Recorded class for every chapter',
      'Important topics',
      'Most important objective questions',
      'Most important theory questions: 2-mark and 5-mark',
      'Master plan for 30 days'
    ],
    description = case slug
      when 'class-12-physics-crash-course' then
        'Every Class 12 Physics chapter as a recorded class: your last attempt to score 90% in the last 30 days, with important topics, the most important objective and theory questions, and a 30-day master plan.'
      when 'class-12-chemistry-crash-course' then
        'Class 12 Physical Chemistry (Solutions, Electrochemistry, Chemical Kinetics) as recorded classes: your last attempt to score 90% in the last 30 days, with important topics, the most important objective and theory questions, and a 30-day master plan.'
      when 'class-12-maths-crash-course' then
        'Every Class 12 Maths chapter as a recorded class: your last attempt to score 90% in the last 30 days, with important topics, the most important objective and theory questions, and a 30-day master plan.'
      else description
    end
where slug in ('class-12-physics-crash-course', 'class-12-chemistry-crash-course', 'class-12-maths-crash-course');
