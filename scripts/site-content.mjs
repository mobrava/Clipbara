// Copy for the official site. Templates live in build-site.mjs.
// Keep every claim in line with README.md and docs/privacy.html.
export const repo = 'https://github.com/mobrava/Clipbara';
export const store = 'https://apps.apple.com/app/apple-store/id6803537696?pt=129317403&ct=official_website&mt=8';
export const release = `${repo}/releases/latest`;
const storeHref = store.replaceAll('&', '&amp;');
const brew = '<code>brew install --cask mobrava/tap/clipbara</code>';

// Mirror the sample content in the native panel renders. No clipboard access.
const notarize = 'xcrun notarytool submit build/App.dmg --keychain-profile notary --wait';
const greeting = ko => [
 'func greeting(for name: String) -> String {',
 '    let hour = Calendar.current.component(.hour, from: .now)',
 ko ? '    return hour < 12 ? "좋은 아침이에요, \\(name)님" : "안녕하세요, \\(name)님"'
    : '    return hour < 12 ? "Good morning, \\(name)" : "Hello, \\(name)"',
 '}'
].join('\n');

export const content = {
 en: {
  title: 'Clipbara | Clipboard Manager for Mac & iPhone',
  description: 'Find what you copied, keep your favorites in Pinboards, and paste clips in order. Free and open-source on Mac. Optional iPhone sync with the App Store edition.',
  features: 'Features', privacy: 'Privacy', download: 'Download', help: 'FAQ', updates: 'Updates', get: 'Download', skip: 'Skip to content', menu: 'Open navigation',

  hero: 'Paste from <span>your <em>past.</em></span>',
  sub: 'Press <span class="nowrap"><kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd></span> on your Mac to find text, photos and links you copied earlier.',
  cta: 'Free Mac download', secondary: '<span><span class="long">Get on the</span> App Store</span>',
  note: 'GitHub · macOS 14+', storeNote: 'Mac + iPhone · 7-day trial',
  demo: {
   title: 'Try Clipbara with sample clips', search: 'Find a clip', tabs: ['History', 'Pinboard'], hint: 'Preview a sample clip',
   empty: 'No matching sample clips.', clear: 'Clear search', previous: 'Previous clip', next: 'Next clip', close: 'Close',
   history: [
    ['Photo of a pug in a blanket', 'pug', 'image'], ['Greeting code', greeting(false), 'code'],
    ['Apple design guidelines link', 'https://developer.apple.com/design/human-interface-guidelines/color'],
    ['Photo of a fjord', 'fjord', 'image'], ['Color', '#FF6A3D', 'color'],
    ['Flight details', 'Flight UA 837  SFO to NRT\nFri, Oct 9 at 11:05 AM  Gate G92\nConfirmation K7Q2ZP\nSeat 34A (window)']
   ],
   pinned: [
    ['Signature', 'Minji Park\nProduct Designer, Northwind\nminji@northwind.co  +1 (415) 555-0142'], ['Brand blue', '#3F63E2', 'color'],
    ['Busy reply', 'Thanks for reaching out! I’m heads-down on a release this week and will get back to you by Friday.'],
    ['Notarize', notarize, 'code'], ['Address', '548 Market St, Suite 300\nSan Francisco, CA 94104'], ['Accent', '#FF6A3D', 'color']
   ]
  },
  featureHeading: 'How to reuse a clip',
  tips: [
   ['search', 'Find it with a word', 'Open the panel and start typing. Search by title or content, then narrow it down by type or date.'],
   ['pin', 'Pin the usual replies', 'Keep signatures, replies and code snippets in Pinboards. Jump between tabs with <span class="nowrap"><kbd>⌘</kbd><kbd>1</kbd></span> to <span class="nowrap"><kbd>⌘</kbd><kbd>9</kbd></span>.'],
   ['preview', 'Check before pasting', 'Press <kbd>Space</kbd> to preview or <span class="nowrap"><kbd>⌘</kbd><kbd>E</kbd></span> to edit text. Pick a clip, then press <span class="nowrap"><kbd>⌘</kbd><kbd>V</kbd></span> in the app you were using.']
  ],
  queueLabel: 'Clip Queue', queueHeading: 'Copy three things.<br>Switch apps once.',
  queueText: 'Choose Start Clip Queue in the menu bar. Copy a name, an email and a phone number. Switch to the form and press <span class="nowrap"><kbd>⌘</kbd><kbd>V</kbd></span> in each field to paste them in order.',
  queueNote: 'Try three pastes.', queueTry: 'Paste', queueReset: 'Try again', queueDone: 'All three fields are filled.',
  queueFields: [['Name', 'Minji Park'], ['Email', 'minji@northwind.co'], ['Phone', '+1 (415) 555-0142']],
  syncLabel: 'Mac + iPhone', syncHeading: 'Copy on Mac.<br>Reply on iPhone.',
  syncText: 'Save a reply to a Pinboard on your Mac. With iCloud sync on, you can tap that same reply on the Clipbara keyboard to insert it into a message on your iPhone.',
  syncLink: 'Get on the App Store', syncNote: 'iOS 26+ · 7-day trial, then a one-time purchase',
  syncAlt: 'The Clipbara keyboard on iPhone inserting a saved reply into a message',
  privacyHeading: 'Where does your clipboard history go?',
  facts: [
   ['mac', 'On your Mac by default', 'Clips stay on your Mac. If you turn on sync, they travel between your devices through your private iCloud database.'],
   ['lock', 'Leave sensitive apps out', 'Exclude apps like your password manager from history. Set how long you want Clipbara to keep the rest.'],
   ['code', 'Open for inspection', 'No Clipbara account, no usage tracking. See how the app handles your data in the source code on GitHub.']
  ],
  privacyLink: 'Privacy policy', sourceLink: 'Source code',
  downloadHeading: 'Where will you use Clipbara?',
  downloadText: 'Both editions include search, Pinboards, Clip Queue and optional direct paste. Install just one on your Mac.',
  editions: [
   {name: 'Mac only', price: 'Free', sub: 'Choose a .dmg under Assets on GitHub, or install with Homebrew.', button: 'Get it on GitHub',
    rows: [['Requires', 'macOS 14+ · Apple silicon and Intel'], ['Storage', 'On your Mac']]},
   {name: 'Mac and iPhone', price: '7 days free', sub: 'Then pay once for both devices. No subscription.', button: 'Get on the App Store',
    rows: [['Requires', 'macOS 14+ · iOS 26+'], ['Storage', 'On device, with optional iCloud sync']]}
  ],

  copy: 'Copy Homebrew command', copied: 'Copied', copyFail: 'Select and copy the command.',
  signed: 'The DMG is signed with <strong>Developer ID Application: MinSang Kim (5DH57J8HLC)</strong> and notarized by Apple.',
  safetyLink: 'Official download channels',

  faqHeading: 'Questions',
  faqs: [
   ['Is Clipbara free?', 'The direct-download and Homebrew editions for Mac are free and open source. The App Store edition has a 7-day trial, followed by a one-time purchase that unlocks both Mac and iPhone. There is no subscription.'],
   ['Which Mac edition should I choose?', 'Choose the App Store edition if you want iCloud sync and the iPhone companion. Choose the free DMG or Homebrew edition for local history on your Mac. The editions keep separate histories. You can export and import your history in Settings → General → Backup.'],
   ['Does selecting a clip paste it into my app?', 'By default, selecting a clip puts it back on the clipboard and closes the panel. Press ⌘V in the app you were using. In both editions, enable Paste into the Active App in Settings → Pasting and grant Accessibility permission to automate that last step.'],
   ['How do iPhone sync and clipboard saving work?', 'Sync between Mac and iPhone is supported. Turn on iCloud sync in the App Store edition to share saved text, links, and images. Saving new copies on iPhone works differently: use the Paste button, the share sheet, or Save Clipboard When Opening. Clipbara does not continuously collect copies from other apps while it is closed. Images sync according to your sync settings and size limits; file items such as PDF documents do not sync.'],
   ['Where is my clipboard history stored?', 'Your Mac stores it locally. Optional iCloud sync in the App Store edition uses your private iCloud database. Clipbara does not run a server for your clips or collect analytics. You can exclude apps, set retention limits, and delete history in Settings.'],
   ['Where can I get help or report a problem?', 'Open an issue in the <a href="https://github.com/mobrava/Clipbara/issues">official GitHub repository</a>. Include your macOS or iOS version, the Clipbara version, and whether you use the App Store or DMG edition. Never include passwords or private clipboard contents.']
  ],

  product: 'Product', resources: 'Resources', source: 'Source code', safety: 'Official downloads',
  footerBlurb: 'A clipboard manager for Mac,<br>with an iPhone app.',
  copyright: '© 2026 Clipbara · Open source under GPL-3.0', languageLabel: 'Language',

  securityTitle: 'Official Clipbara downloads',
  securityLead: 'Get Clipbara from the project’s own distribution channels.',
  securitySections: [
   ['Where to download', `<ul><li><a href="${storeHref}">Apple App Store</a>: app ID 6803537696, developed by MinSang Kim.</li><li><a href="${release}">GitHub Releases</a>: mobrava/Clipbara.</li><li>Homebrew: ${brew}.</li></ul>`],
   ['Check the source, not just the logo', '<p>A copied logo or an ad above the search results does not make a site official. Follow the links from this page, the official GitHub repository, or the App Store listing. A legitimate third-party review or open-source mirror is not necessarily an impersonation.</p>'],
   ['Signed Mac downloads', '<p>The official DMG edition is signed with <strong>Developer ID Application: MinSang Kim</strong> (Team ID <code>5DH57J8HLC</code>) and notarized by Apple. We do not ask you to disable macOS security protections or run an activation script. A signature from a different developer is not proof that a file is ours.</p>'],
   ['Found a suspicious site?', `<p>Keep the full URL and a screenshot. Do not run its installer or share account details. <a href="${repo}/issues">Report it to the Clipbara project on GitHub</a>. Reports are reviewed before any public warning is made.</p>`]
  ]
 },

 ko: {
  title: 'Clipbara | Mac과 iPhone을 위한 클립보드 매니저',
  description: '복사 기록을 검색하고, 자주 쓰는 내용은 핀보드에 모아두세요. Mac 무료 오픈소스 앱. App Store판에서 iPhone과 iCloud 동기화도 사용할 수 있어요.',
  features: '기능', privacy: '개인정보', download: '다운로드', help: '자주 묻는 질문', updates: '업데이트', get: '다운로드', skip: '본문으로 바로가기', menu: '메뉴 열기',

  hero: '아까 복사한 거, <span><em>여기</em> 있어요.</span>',
  sub: 'Mac에서 <span class="nowrap"><kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd>를</span> 누르면 <br class="compact">복사한 글과 사진, 링크가 한눈에 보여요.',
  cta: 'Mac용 무료 다운로드', secondary: 'App Store에서 받기',
  note: 'GitHub · macOS 14+', storeNote: 'Mac + iPhone · 7일 무료 체험',
  demo: {
   title: 'Clipbara 복사 기록 체험', search: '예시 기록 검색', tabs: ['기록', '핀보드'], hint: '예시 카드를 눌러 보세요',
   empty: '일치하는 예시가 없어요.', clear: '검색어 지우기', previous: '이전 카드', next: '다음 카드', close: '닫기',
   history: [
    ['담요를 두른 강아지 사진', 'pug', 'image'],
    ['인사말 코드', greeting(true), 'code'],
    ['Apple 디자인 가이드 링크', 'https://developer.apple.com/kr/design/human-interface-guidelines/'],
    ['피오르 사진', 'fjord', 'image'],
    ['색상', '#FF6A3D', 'color'],
    ['제주 여행', '제주 여행\n10월 9일(금) 오전 11:05 김포 출발\n예약번호 K7Q2ZP\n좌석 34A (창가)']
   ],
   pinned: [
    ['메일 서명', '박민지 | 프로덕트 디자이너\n한결랩\nminji@hangyeol.studio  010-1234-5678'],
    ['브랜드 블루', '#3F63E2', 'color'],
    ['바쁠 때 답장', '연락 주셔서 감사합니다! 이번 주는 출시 준비로 바빠서 금요일까지 답변드릴게요.'],
    ['공증', notarize, 'code'], ['사무실 주소', '서울 성동구 연무장길 12, 3층\n(우) 04782'], ['포인트 컬러', '#FF6A3D', 'color']
   ]
  },
  featureHeading: '복사한 내용을 다시 쓰는 법',
  tips: [
   ['search', '기억나는 단어로 검색', '패널을 열고 바로 입력하세요. 제목이나 내용으로 찾고, 유형과 날짜로 좁힐 수 있어요.'],
   ['pin', '매번 쓰는 건 핀보드에', '메일 서명이나 자주 보내는 답장을 모아 두세요. <span class="nowrap"><kbd>⌘</kbd><kbd>1</kbd></span>부터 <span class="nowrap"><kbd>⌘</kbd><kbd>9</kbd></span>로 탭을 오갈 수 있어요.'],
   ['preview', '붙여넣기 전에 확인', '<kbd>Space</kbd>로 크게 보고, 글은 <span class="nowrap"><kbd>⌘</kbd><kbd>E</kbd></span>로 고치세요. 카드를 고른 뒤 원래 앱에서 <span class="nowrap"><kbd>⌘</kbd><kbd>V</kbd>로</span> 붙여넣어요.']
  ],
  queueLabel: '클립 대기열', queueHeading: '세 번 복사해도<br>앱 전환은 한 번만.',
  queueText: '메뉴 막대에서 ‘클립 대기열 시작’을 누르고 이름, 이메일, 전화번호를 차례로 복사하세요. 입력할 칸마다 <span class="nowrap"><kbd>⌘</kbd><kbd>V</kbd>를</span> 누르면 복사한 순서대로 들어가요.',
  queueNote: '버튼을 세 번 눌러 보세요.', queueTry: '붙여넣기', queueReset: '다시 해보기', queueDone: '세 칸을 다 채웠어요.',
  queueFields: [['이름', '박민지'], ['이메일', 'minji@hangyeol.studio'], ['전화번호', '010-1234-5678']],
  syncLabel: 'Mac + iPhone', syncHeading: 'Mac에 저장한 답장을<br>iPhone에서도.',
  syncText: '자주 보내는 답장을 Mac에서 핀보드에 넣어 두세요. 두 기기에서 iCloud 동기화를 켜면 iPhone의 Clipbara 키보드에서도 같은 답장을 골라 보낼 수 있어요.',
  syncLink: 'App Store에서 받기', syncNote: 'iOS 26 이상 · 7일 체험 후 한 번만 구매',
  syncAlt: '저장한 문구를 메시지에 넣는 iPhone용 Clipbara 키보드',
  privacyHeading: '복사 기록은 어디에 저장되나요?',
  facts: [
   ['mac', '기본은 내 Mac에', '글과 사진은 내 Mac에 저장돼요. 동기화를 켰을 때만 내 iCloud를 통해 다른 기기로 보내요.'],
   ['lock', '민감한 앱은 제외', '비밀번호 관리자처럼 기록을 남기고 싶지 않은 앱은 설정에서 제외하세요. 보관 기간도 정할 수 있어요.'],
   ['code', '직접 확인할 수 있는 코드', 'Clipbara는 회원가입도 사용 추적도 없어요. 앱이 복사 기록을 다루는 방식은 GitHub에 공개돼 있어요.']
  ],
  privacyLink: '개인정보처리방침', sourceLink: '소스 코드',
  downloadHeading: '어디에서 쓰고 싶으세요?',
  downloadText: '두 버전 모두 검색, 핀보드, 클립 대기열과 바로 붙여넣기를 지원해요. Mac에는 하나만 설치하세요.',
  editions: [
   {name: 'Mac에서만', price: '무료', sub: 'GitHub의 Assets에서 .dmg 파일을 받거나 Homebrew로 설치하세요.', button: 'GitHub에서 무료로 받기',
    rows: [['필요한 환경', 'macOS 14 이상 · Apple silicon, Intel'], ['저장 위치', '내 Mac']]},
   {name: 'Mac과 iPhone에서', price: '7일 무료 체험', sub: '한 번 구매하면 두 기기에서 계속 써요. 구독은 없어요.', button: 'App Store에서 받기',
    rows: [['필요한 환경', 'macOS 14 이상 · iOS 26 이상'], ['저장 위치', '내 기기 · iCloud 동기화 선택']]}
  ],

  copy: 'Homebrew 명령어 복사', copied: '복사했어요', copyFail: '명령어를 선택해서 복사해 주세요.',
  signed: 'DMG는 <strong>Developer ID Application: MinSang Kim (5DH57J8HLC)</strong>으로 서명하고 Apple 공증을 받았어요.',
  safetyLink: '공식 다운로드 경로',

  faqHeading: '자주 묻는 질문',
  faqs: [
   ['Clipbara는 무료인가요?', 'Mac용 DMG와 Homebrew판은 무료 오픈소스예요. App Store판은 7일 무료 체험 후 한 번 구매하면 Mac과 iPhone에서 사용할 수 있어요. 구독은 없어요.'],
   ['어떤 Mac 버전을 받으면 되나요?', 'iCloud 동기화와 iPhone 앱이 필요하면 App Store판을, Mac에서만 쓰려면 무료 DMG나 Homebrew판을 받으세요. 두 버전의 기록은 따로 저장돼요. 설정 → 일반 → 백업에서 내보내기와 가져오기로 옮길 수 있어요.'],
   ['기록을 누르면 바로 붙여넣어지나요?', '기본 동작은 선택한 내용을 클립보드에 넣고 패널을 닫는 거예요. 사용하던 앱에서 ⌘V를 누르면 붙여넣어져요. 두 버전 모두 설정 → 붙여넣기에서 ‘앞에 있는 앱에 바로 붙여넣기’를 켜고 macOS 손쉬운 사용 권한을 허용하면 이 단계도 자동으로 처리해요.'],
   ['iPhone 동기화와 자동 저장은 어떻게 동작하나요?', 'Mac과 iPhone 간 동기화는 지원해요. App Store판에서 iCloud 동기화를 켜면 저장한 텍스트·링크·이미지를 함께 볼 수 있어요. 다만 iPhone의 새 복사 내용은 붙여넣기·공유 또는 ‘앱을 열 때 저장’ 기능으로 기록에 추가해요. 앱을 닫아 둔 상태에서 다른 앱의 복사 내용을 계속 수집하는 기능은 아니에요. 이미지는 동기화 설정과 용량 제한에 따라 전송되며, PDF 같은 문서의 파일 항목 자체는 동기화되지 않아요.'],
   ['복사 기록은 어디에 저장되나요?', 'Mac에 로컬로 저장돼요. App Store판에서 동기화를 켜면 개인 iCloud 데이터베이스를 사용해요. Clipbara는 클립을 보관하는 개발자 서버나 분석 도구를 사용하지 않아요. 설정에서 앱 제외, 보관 기간, 기록 삭제를 관리할 수 있어요.'],
   ['문제가 생기면 어디로 문의하나요?', '<a href="https://github.com/mobrava/Clipbara/issues">공식 GitHub 저장소</a>에 이슈를 남겨 주세요. macOS나 iOS 버전, Clipbara 버전, App Store판인지 DMG판인지를 알려주시면 확인에 도움이 돼요. 비밀번호나 개인적인 복사 내용은 올리지 마세요.']
  ],

  product: '제품', resources: '도움말', source: '소스 코드', safety: '공식 다운로드',
  footerBlurb: 'Mac용 클립보드 매니저,<br>iPhone 앱 포함.',
  copyright: '© 2026 Clipbara · GPL-3.0 오픈소스', languageLabel: '언어',

  securityTitle: 'Clipbara 공식 다운로드',
  securityLead: '프로젝트가 직접 배포하는 경로에서 받아 주세요.',
  securitySections: [
   ['공식 배포 경로', `<ul><li><a href="${storeHref}">Apple App Store</a>: 앱 ID 6803537696, 개발자 MinSang Kim.</li><li><a href="${release}">GitHub Releases</a>: mobrava/Clipbara.</li><li>Homebrew: ${brew}.</li></ul>`],
   ['로고보다 주소를 확인해 주세요', '<p>같은 로고를 쓰거나 검색 광고 맨 위에 있다고 공식 사이트인 것은 아니에요. 이 페이지, 공식 GitHub 저장소, App Store 페이지의 링크를 따라가세요. 정상적인 소개 글이나 오픈소스 재배포 사이트가 모두 사칭인 것은 아니에요.</p>'],
   ['Mac 설치 파일의 서명', '<p>공식 DMG판은 <strong>Developer ID Application: MinSang Kim</strong>(Team ID <code>5DH57J8HLC</code>)으로 서명하고 Apple 공증을 받아 배포해요. macOS 보안 기능을 끄거나 활성화 스크립트를 실행하라고 요구하지 않아요. 다른 개발자의 서명이 있다는 것만으로 공식 파일이라고 볼 수 없어요.</p>'],
   ['의심스러운 사이트를 발견했다면', `<p>전체 URL과 화면을 남겨 주세요. 설치 파일은 실행하지 말고 계정 정보도 입력하지 마세요. <a href="${repo}/issues">Clipbara 공식 GitHub에 제보</a>해 주시면 사실을 확인한 뒤 대응할게요.</p>`]
  ]
 }
};
