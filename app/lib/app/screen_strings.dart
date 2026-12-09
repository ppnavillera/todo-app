/// 4A-1 로그인·설정·첫 화면의 화면 문구와 접근성 이름을 한 파일에 모은다 (계약 단계 0, Q84).
///
/// 표시: [확인: 원본 화면] = 원본 캡처·spec 문구 그대로. [임시] = 캡처도 명세 문구도 없어 보통 말로 지은 것 (Q84, 새로 정함) —
/// 사람이 캡처를 주면 이 파일만 바꾼다. `{앱 이름}` 은 임시로 「할일앱」 (CLAUDE.md §1).
library;

/// 앱 이름 자리 [임시].
const String appName = '할일앱';

// ── 접근성 이름 (계약 3장). 화면 문구와 따로 둔다 ─────────────────────────────

const String a11yEmailStart = '이메일로 로그인';
const String a11yNext = '다음';
const String a11yBack = '뒤로';
const String a11yEmailField = '로그인 이메일';
const String a11yPasswordField = '로그인 비밀번호';
const String a11ySignUpPasswordField = '가입 비밀번호';
const String a11ySignInButton = '로그인 버튼';
const String a11ySignUpButton = '회원가입';
const String a11yShowPassword = '비밀번호 표시';
const String a11yForgotPassword = '비밀번호 찾기';
const String a11yNewPasswordField = '새 비밀번호';
const String a11yToLogin = '로그인으로';
const String a11yToList = '목록으로';
const String a11yAuthError = '로그인 오류';
const String a11ySave = '저장';
const String a11ySettings = '설정';
const String a11yLogout = '로그아웃';
const String a11yListLoaded = '목록 불러옴';
const String a11yRetry = '다시 시도';
const String a11yMenuOpen = '메뉴 열기';
const String a11yMenu = '메뉴';
const String a11yAdd = '추가';
const String a11yQuickAddOpen = '빠른 추가 열기';
const String a11yQuickAdd = '빠른 추가';
const String a11yNewTaskTitle = '새 할 일 제목';
const String a11yTaskAdd = '할 일 추가';

/// 메뉴 줄의 접근성 이름 (계약 3장 `메뉴 {이름}`).
String a11yMenuRow(String name) => '메뉴 $name';

/// 메뉴 줄 오른쪽의 개수를 읽는 이름. 줄 이름과 따로 둔 노드다 (줄 이름은 `메뉴 {이름}` 그대로).
String a11yMenuCount(int count) => '개수 $count';

/// 새로 만들기 이름 창의 이름 칸 (계약 3장에 없는 새 이름, 평가 때 알린다).
const String a11yNameField = '이름';

// ── 첫 화면·이메일·가입·비밀번호 ──────────────────────────────────────────

/// [확인: 원본 화면] 첫 화면의 단추.
const String landingEmailButton = '이메일로 로그인';

/// [확인: 원본 화면] 이메일 화면 제목 (spec S1).
const String emailTitle = '로그인 / 회원 가입';

/// [확인: 원본 화면] 이메일 칸 이름표.
const String emailLabel = '이메일';

/// [확인: 원본 화면] 이메일 화면의 단추 (spec S1).
const String nextButton = '다음';

/// [확인: 원본 화면] 가입 화면 제목·단추 (spec §6).
const String signUpTitle = '회원가입';

/// [확인: 원본 화면] 가입 화면 안내 (spec §6). `{이메일}` 자리에 정리한 이메일을 넣는다.
String signUpGuide(String email) => '$email을(를) 사용하여 가입하세요.';

/// [확인: 원본 화면] 가입 비밀번호 칸 힌트 — 숫자만 6~64 에서 8~64 로 바뀌었다 (Q81, 새로 정함).
const String signUpPasswordHint = '비밀번호 설정: 8~64자';

/// [임시, Q84] 비밀번호 화면의 칸 이름표·단추·링크.
const String passwordLabel = '비밀번호';
const String signInButton = '로그인';
const String forgotPasswordLink = '비밀번호 찾기';

/// [새로 정함: spec §7.3] 자격 증명 오류 (Q7). 가입 중 이미 가입된 이메일 (spec §7.3 `EMAIL_TAKEN`, Q81 계약).
const String invalidCredentialsMessage = '이메일 또는 비밀번호가 올바르지 않습니다.';
const String emailTakenMessage = '이미 가입된 이메일입니다.';

// ── 재설정 ─────────────────────────────────────────────────────────────

/// [임시, Q84] 재설정 요청 화면 (spec §6 「새로 정함」은 문구가 없다).
const String resetRequestTitle = '비밀번호 찾기';
String resetRequestSent(String email) => '$email(으)로 비밀번호 재설정 메일을 보냈습니다. 메일함을 확인하세요.';

/// [임시, Q84] `/reset-password` 정식 화면.
const String resetTitle = '새 비밀번호 설정';
const String resetNewPasswordLabel = '새 비밀번호';
const String resetPasswordHint = '8~64자';
const String resetNoSessionGuide = '재설정 링크가 없거나 올바르지 않습니다. 로그인 화면에서 비밀번호 찾기를 다시 하세요.';
const String resetNeedMailGuide = '비밀번호는 재설정 메일의 링크로만 바꿀 수 있습니다. 로그인 화면의 비밀번호 찾기에서 메일을 받으세요.';
const String resetToLoginButton = '로그인으로';
const String resetToListButton = '목록으로';
const String resetSaveButton = '저장';

// ── 설정·로그아웃 [임시, Q84] ───────────────────────────────────────────

const String settingsTitle = '설정';
const String logoutButton = '로그아웃';

// ── 기본함 첫 화면 (Q79) ────────────────────────────────────────────────

/// [확인: 원본 화면, D-12] 받은편지함 화면의 제목. 서버 행 이름(「받은편지함」)과 상관없이 늘 이 글자다.
const String inboxTitle = '기본함';

/// [확인: 원본 화면 `10-quickadd-empty`] 빠른 추가 칸의 힌트.
const String quickAddHint = '무엇을 하고 싶으신가요?';

// ── 메뉴 (spec §5.11.12, 캡처 `02-menu`) ───────────────────────────────

/// [확인: 원본 화면] 전체·오늘·내일·다음 7일, 태그, 아래 단추.
const String smartAllName = '전체';
const String smartTodayName = '오늘';
const String smartTomorrowName = '내일';
const String smartWeekName = '다음 7일';
const String menuTagsRow = '태그';
const String menuAddButton = '추가';

/// [임시, Q84·계약 Q-a] 「추가」 → 「새로 만들기」 → 목록·태그, 이름 한 칸 창.
const String menuCreateNew = '새로 만들기';
const String menuCreateList = '목록';
const String menuCreateTag = '태그';
const String newListDialogTitle = '새 목록';
const String newTagDialogTitle = '새 태그';
const String nameFieldLabel = '이름';
const String dialogCancel = '취소';
const String dialogSave = '저장';

/// [spec §5.11.12] 길게 누르기(오른쪽 클릭) 메뉴와 고정 안내.
const String menuPin = '고정';
const String menuUnpin = '고정 취소';
const String pinnedNotice = '고정됨';
const String unpinnedNotice = '고정 취소';

/// [Q61 임시] 저장 실패 줄과 같은 문구.
const String saveFailedNotice = '저장하지 못했습니다';

/// [임시, Q84·Q79] 이 기기에 기본함 행이 아직 없을 때의 줄, 첫 당겨오기 실패 안내와 단추.
const String inboxLoading = '불러오는 중…';
const String inboxLoadFailed = '목록을 불러오지 못했습니다.';
const String inboxRetryButton = '다시 시도';
