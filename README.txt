🎵 Syno 앱 - 다음 곡 재생 재시도 로직 추가

📦 파일 구조:
syno_retry/
└── lib/
    └── services/
        └── music_service.dart  → lib/services/ 복사

✅ 수정 내용:

1. 재시도 로직 추가
   - 재생 실패 시 최대 3번 재시도
   - 재시도 간격: 2초 → 4초 → 6초

2. 스마트 스킵
   - 3번 모두 실패 시 다음 곡으로 자동 스킵

3. 로그 개선
   - 시도 횟수 표시
   - 성공/실패 명확히 구분

📝 적용 방법:

Windows:
copy /y syno_retry\lib\services\music_service.dart your_project\lib\services\

Mac/Linux:
cp syno_retry/lib/services/music_service.dart your_project/lib/services/

그 다음:
flutter run

🎯 작동 방식:

곡 종료 → 다음 곡 재생 시도
  ├─ 실패 → 2초 대기 후 재시도
  ├─ 실패 → 4초 대기 후 재시도
  └─ 실패 → 6초 대기 후 다음 곡 스킵

⚠️ 참고:
- NAS가 슬립 모드일 때 시간이 더 걸릴 수 있음
- 재시도 로직이 이를 자동으로 처리
