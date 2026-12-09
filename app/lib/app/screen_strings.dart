/// 4A-1 로그인·설정·첫 화면의 화면 문구와 접근성 이름을 한 파일에 모은다 (계약 단계 0, Q84).
///
/// 표시: [원본] = 원본 캡처·spec 문구 그대로. [임시] = 캡처도 명세 문구도 없어 보통 말로 지은 것 (Q84, 새로 정함) —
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

// ── 첫 화면·이메일·가입·비밀번호 ──────────────────────────────────────────

/// [원본] 첫 화면의 단추.
const String landingEmailButton = '이메일로 로그인';

/// [원본] 이메일 화면 제목 (spec S1).
const String emailTitle = '로그인 / 회원 가입';

/// [원본] 이메일 칸 이름표.
const String emailLabel = '이메일';

/// [원본] 이메일 화면의 단추 (spec S1).
const String nextButton = '다음';

/// [원본] 가입 화면 제목·단추 (spec §6).
const String signUpTitle = '회원가입';

/// [원본] 가입 화면 안내 (spec §6). `{이메일}` 자리에 정리한 이메일을 넣는다.
String signUpGuide(String email) => '$email을(를) 사용하여 가입하세요.';

/// [원본] 가입 비밀번호 칸 힌트 — 숫자만 6~64 에서 8~64 로 바뀌었다 (Q81, 새로 정함).
const String signUpPasswordHint = '비밀번호 설정: 8~64자';

/// [임시, Q84] 비밀번호 화면의 칸 이름표·단추·링크.
const String passwordLabel = '비밀번호';
const String signInButton = '로그인';
const String forgotPasswordLink = '비밀번호 찾기';

/// [원본, spec §7.3] 자격 증명 오류 (Q7). 가입 중 이미 가입된 이메일 (spec §7.3 `EMAIL_TAKEN`, Q81 계약).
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

/// [원본 용어, D-12] 받은편지함 화면의 제목. 서버 행 이름(「받은편지함」)과 상관없이 늘 이 글자다.
const String inboxTitle = '기본함';

/// [임시, Q84·Q79] 이 기기에 기본함 행이 아직 없을 때의 줄, 첫 당겨오기 실패 안내와 단추.
const String inboxLoading = '불러오는 중…';
const String inboxLoadFailed = '목록을 불러오지 못했습니다.';
const String inboxRetryButton = '다시 시도';
