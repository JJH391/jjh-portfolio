// ==============================================
// 1. 공통 및 사운드/이펙트 시스템
// ==============================================
let isSoundOn = true;
const sfx = { 
    buy: new Audio('./assets/sounds/buy.mp3'), 
    tear: new Audio('./assets/sounds/pack-tear.mp3'), 
    flip: new Audio('./assets/sounds/card-flip.mp3'), 
    reward: new Audio('./assets/sounds/reward.mp3'), 
    epic: new Audio('./assets/sounds/reward.mp3'), 
    rare: new Audio('./assets/sounds/buy.mp3'), 
    jackpot: new Audio('./assets/sounds/reward.mp3') 
};

function playSound(name) { 
    if(!isSoundOn) return; 
    try { if(sfx[name]) { sfx[name].currentTime = 0; sfx[name].play().catch(()=>{}); } } catch(e){} 
}
function toggleSound() { 
    isSoundOn = !isSoundOn; 
    document.getElementById('btn-sound').innerText = isSoundOn ? '🔊' : '🔇'; 
    if(currentUser) { gameState.sound = isSoundOn; saveGame(); } 
}

function createConfetti() {
    const colors =['#facc15', '#ef4444', '#3b82f6', '#10b981', '#a855f7', '#ec4899'];
    for(let i=0; i<80; i++) {
        let conf = document.createElement('div'); 
        conf.className = 'jackpot-confetti w-3 h-3 rounded-sm';
        conf.style.backgroundColor = colors[Math.floor(Math.random()*colors.length)];
        conf.style.left = Math.random() * 100 + 'vw'; 
        conf.style.top = '-20px';
        conf.style.animationDuration = (Math.random() * 2 + 2) + 's';
        document.body.appendChild(conf); 
        setTimeout(() => conf.remove(), 4000);
    }
}

function showToast(title, msg, isError = false) {
    const box = document.createElement('div'); 
    const borderColor = isError ? 'border-red-500' : 'border-yellow-500';
    const titleColor = isError ? 'text-red-400' : 'text-yellow-400';
    
    box.className = `bg-gray-800 border-l-4 ${borderColor} p-4 rounded shadow-2xl toast-enter flex flex-col min-w-[250px] z-[9999]`;
    box.innerHTML = `<span class="font-bold ${titleColor} text-sm">${title}</span><span class="text-white text-sm">${msg}</span>`;
    document.getElementById('toast-container').appendChild(box);
    
    setTimeout(() => { 
        box.classList.replace('toast-enter', 'toast-leave'); 
        setTimeout(()=>box.remove(), 500); 
    }, 3000);
}

function formatTimeLeft(ms) {
    if(ms <= 0) return "00:00:00";
    const h = Math.floor(ms / (1000 * 60 * 60)).toString().padStart(2, '0');
    const m = Math.floor((ms / 1000 / 60) % 60).toString().padStart(2, '0');
    const s = Math.floor((ms / 1000) % 60).toString().padStart(2, '0');
    return `${h}:${m}:${s}`;
}

// ==============================================
// 2. DB 및 세이브 구조 (에러 방지 딥머지 적용)
// ==============================================
let currentUser = null; 
let isAdmin = false;
const ADMIN_ID = 'jjh391'; 
const ADMIN_PW = '091006.com!';
const MAX_LEVEL = 100; 
const CARD_BACK_URL = "https://tcg.pokemon.com/assets/img/global/tcg-card-back-2x.jpg"; 
let RUNTIME_CARD_DB = {}; 

const DEFAULT_STATE = {
    currency: 5000, tickets: 0, level: 1, exp: 0, inventory: {}, miniCardDB: {},
    lastAttendance: 0, nextResets: { daily: 0, weekly: 0, monthly: 0 },
    questProgress: {}, questClaimed: {}, pity: 0, sound: true,
    binder: Array(9).fill(null), battleDeck: Array(6).fill(null),
    achievements: {}, title: '', battlesToday: 0, lastBattleDate: 0,
    dailyShop:[], lastDailyDate: '', stats: { packs: 0, coinsEarned: 0, battles: 0, crafts: 0 },
    cosmetics: { ownedSleeves: ['default'], currentSleeve: 'default', avatar: 0 },
    enhancements: {}, marketRates: { date: '', rates: {} }, tower: { floor: 1, usedCards: [], date: '' },
    towerDeck: Array(3).fill(null)
};
let gameState = JSON.parse(JSON.stringify(DEFAULT_STATE));

function getGlobalDB() { return JSON.parse(localStorage.getItem('pokemonTcgUsers_V3') || '{}'); }
function saveGlobalDB(db) { localStorage.setItem('pokemonTcgUsers_V3', JSON.stringify(db)); }
function getTradesDB() { return JSON.parse(localStorage.getItem('pokemonTcgTrades_V3') || '[]'); }
function saveTradesDB(tdb) { localStorage.setItem('pokemonTcgTrades_V3', JSON.stringify(tdb)); }
function getAuctionDB() { return JSON.parse(localStorage.getItem('pokemonTcgAuction_V1') || '[]'); }
function saveAuctionDB(adb) { localStorage.setItem('pokemonTcgAuction_V1', JSON.stringify(adb)); }

function switchAuthTab(tab) {
    document.getElementById('auth-msg').innerText = "";
    if (tab === 'login') {
        document.getElementById('login-section').classList.remove('hidden'); 
        document.getElementById('signup-section').classList.add('hidden');
        document.getElementById('auth-tab-login').classList.replace('text-gray-500', 'text-blue-400'); 
        document.getElementById('auth-tab-login').classList.add('border-blue-400');
        document.getElementById('auth-tab-signup').classList.replace('text-blue-400', 'text-gray-500'); 
        document.getElementById('auth-tab-signup').classList.remove('border-blue-400');
    } else {
        document.getElementById('login-section').classList.add('hidden'); 
        document.getElementById('signup-section').classList.remove('hidden');
        document.getElementById('auth-tab-login').classList.replace('text-blue-400', 'text-gray-500'); 
        document.getElementById('auth-tab-login').classList.remove('border-blue-400');
        document.getElementById('auth-tab-signup').classList.replace('text-gray-500', 'text-blue-400'); 
        document.getElementById('auth-tab-signup').classList.add('border-blue-400');
    }
}

function login() {
    const id = document.getElementById('login-id').value.trim(); 
    const pw = document.getElementById('login-pw').value; 
    const msg = document.getElementById('auth-msg');
    if(!id || !pw) return msg.innerText = "정보를 입력해주세요.";
    let db = getGlobalDB(); 
    if (!db[ADMIN_ID]) { 
        db[ADMIN_ID] = { pw: btoa(encodeURIComponent(ADMIN_PW)), friends:[], binder:[] }; 
        saveGlobalDB(db); 
    }
    if (db[id]) { 
        if (decodeURIComponent(atob(db[id].pw)) === pw) startSession(id); 
        else msg.innerText = "비밀번호 불일치"; 
    } else msg.innerText = "존재하지 않는 계정입니다.";
}

function signup() {
    const id = document.getElementById('signup-id').value.trim(); 
    const pw = document.getElementById('signup-pw').value; 
    const msg = document.getElementById('auth-msg');
    if(!id || !pw) return msg.innerText = "정보를 입력해주세요."; 
    if(id.length < 3) return msg.innerText = "아이디 3글자 이상 필수";
    let db = getGlobalDB(); 
    if (db[id]) return msg.innerText = "이미 존재하는 아이디입니다.";
    db[id] = { pw: btoa(encodeURIComponent(pw)), friends:[], binder: Array(9).fill(null), title: '' }; 
    saveGlobalDB(db); 
    showToast("가입 완료", "성공적으로 가입되었습니다. 로그인 중..."); 
    startSession(id);
}

async function startSession(id) {
    currentUser = id; 
    isAdmin = (id === ADMIN_ID); 
    localStorage.setItem('pokemonTcgLastUser', id);
    document.getElementById('auth-screen').classList.add('hidden'); 
    document.getElementById('app-container').classList.remove('hidden');
    loadGame(); 
    await initApp(); 
    switchTab('store');
}

function logout() {
    saveGame(); 
    currentUser = null; 
    isAdmin = false; 
    localStorage.removeItem('pokemonTcgLastUser');
    document.getElementById('app-container').classList.add('hidden'); 
    document.getElementById('auth-screen').classList.remove('hidden');
    switchAuthTab('login');
}

function saveGame() { 
    if(!currentUser) return; 
    try { 
        const encoded = btoa(encodeURIComponent(JSON.stringify(gameState))); 
        localStorage.setItem(`pokemonTcgSave_${currentUser}`, encoded); 
        let db = getGlobalDB(); 
        if(db[currentUser]) { 
            db[currentUser].binder = gameState.binder; 
            db[currentUser].title = gameState.title; 
            saveGlobalDB(db); 
        }
    } catch(e) {} 
}

function loadGame() {
    try {
        const saved = localStorage.getItem(`pokemonTcgSave_${currentUser}`);
        if (saved) {
            const data = JSON.parse(decodeURIComponent(atob(saved)));
            // 기존 데이터 병합 및 예외(에러) 방지 딥머지 처리
            gameState.currency = data.currency ?? 5000;
            gameState.tickets = data.tickets ?? 0;
            gameState.level = data.level ?? 1;
            gameState.exp = data.exp ?? 0;
            gameState.inventory = data.inventory ?? {};
            gameState.miniCardDB = data.miniCardDB ?? {};
            gameState.lastAttendance = data.lastAttendance ?? 0;
            gameState.nextResets = data.nextResets ?? { daily: 0, weekly: 0, monthly: 0 };
            gameState.questProgress = data.questProgress ?? {};
            gameState.questClaimed = data.questClaimed ?? {};
            gameState.pity = data.pity ?? 0;
            gameState.sound = data.sound ?? true;
            gameState.achievements = data.achievements ?? {};
            gameState.title = data.title ?? '';
            gameState.battlesToday = data.battlesToday ?? 0;
            gameState.lastBattleDate = data.lastBattleDate ?? 0;
            gameState.dailyShop = data.dailyShop ?? [];
            gameState.lastDailyDate = data.lastDailyDate ?? '';
            gameState.stats = data.stats ?? { packs: 0, coinsEarned: 0, battles: 0, crafts: 0 };
            
            gameState.cosmetics = data.cosmetics || {};
            gameState.cosmetics.ownedSleeves = gameState.cosmetics.ownedSleeves || ['default'];
            gameState.cosmetics.currentSleeve = gameState.cosmetics.currentSleeve || 'default';
            if(gameState.cosmetics.avatar === undefined) gameState.cosmetics.avatar = 0;
            
            gameState.enhancements = data.enhancements || {};
            
            gameState.marketRates = data.marketRates || {};
            gameState.marketRates.date = gameState.marketRates.date || '';
            gameState.marketRates.rates = gameState.marketRates.rates || {};
            
            gameState.tower = data.tower || {};
            gameState.tower.floor = gameState.tower.floor || 1;
            gameState.tower.usedCards = gameState.tower.usedCards || [];
            gameState.tower.date = gameState.tower.date || '';
            
            gameState.binder = data.binder?.length === 9 ? data.binder : Array(9).fill(null);
            gameState.battleDeck = data.battleDeck?.length === 6 ? data.battleDeck : Array(6).fill(null);
            gameState.towerDeck = data.towerDeck?.length === 3 ? data.towerDeck : Array(3).fill(null);
        }
    } catch(e) { 
        console.error("Save Load Error:", e); 
        gameState = JSON.parse(JSON.stringify(DEFAULT_STATE)); // 오류 시 초기화
    }
    
    // 데이터 맵핑 예외 안전장치
    gameState.binder = gameState.binder.map(id => (id && gameState.inventory[id] > 0) ? id : null);
    gameState.battleDeck = gameState.battleDeck.map(id => (id && gameState.inventory[id] > 0) ? id : null);
    gameState.towerDeck = gameState.towerDeck.map(id => (id && gameState.inventory[id] > 0) ? id : null);
    
    if(isAdmin) { gameState.currency = 999999999; gameState.tickets = 9999; gameState.level = MAX_LEVEL; }
    isSoundOn = gameState.sound; 
    document.getElementById('btn-sound').innerText = isSoundOn ? '🔊' : '🔇';
    checkResets(); 
    updateLevelUI(); 
    updateCurrencyUI();
}

function readUserSave(userId) { 
    try { 
        const saved = localStorage.getItem(`pokemonTcgSave_${userId}`); 
        if(saved) return JSON.parse(decodeURIComponent(atob(saved))); 
    } catch(e){} 
    return null; 
}

// ==============================================
// 3. API 호출 및 시스템 초기화
// ==============================================
const API_BASE = "https://api.pokemontcg.io/v2";
const MOCK_SETS =[{ id: "sv3pt5", name: "151 (Scarlet & Violet)", series: "Scarlet & Violet", total: 165, images: { logo: "https://images.pokemontcg.io/sv3pt5/logo.png" } }];
const MOCK_CARDS =[{ id: "sv3pt5-1", name: "Bulbasaur", rarity: "Common", types: ["Grass"], images: { small: "https://images.pokemontcg.io/sv3pt5/1.png" }, nationalPokedexNumbers:[1] }, { id: "sv3pt5-6", name: "Charizard ex", rarity: "Double Rare", types: ["Fire"], images: { small: "https://images.pokemontcg.io/sv3pt5/6.png" }, nationalPokedexNumbers:[6] }];

// 🌟 API 무한 로딩 방지 (AbortController 6초 제한 적용)
async function fetchWithRetry(url, retries = 2) {
    for(let i=0; i<retries; i++) { 
        try { 
            const controller = new AbortController();
            const timeoutId = setTimeout(() => controller.abort(), 6000);
            const res = await fetch(url, { signal: controller.signal }); 
            clearTimeout(timeoutId);
            if(res.ok) return await res.json(); 
        } catch(e) {
            console.log(`Fetch retry ${i+1} failed for ${url}`);
        } 
    } 
    return null;
}

let ALL_SETS =[]; let uiTimerInterval;

async function initApp() {
    try {
        document.getElementById('loading-screen').classList.remove('hidden');
        
        if(!ALL_SETS.length) {
            const data = await fetchWithRetry(`${API_BASE}/sets?orderBy=-releaseDate`);
            if(data && data.data && data.data.length > 0) ALL_SETS = data.data; 
            else { ALL_SETS = MOCK_SETS; RUNTIME_CARD_DB['sv3pt5'] = MOCK_CARDS; }
        }
        if(ALL_SETS.length > 0 && !RUNTIME_CARD_DB[ALL_SETS[0].id]) {
            await fetchSetCards(ALL_SETS[0].id); 
        }
        
        generateDailyMarket(); 
        generateDailyShop(); 
        checkAchievements(); 
        initNewFeatures(); 
    } catch(e) {
        console.error("Initialization Error:", e);
        showToast("초기화 오류", "게임 세팅 중 오류가 발생했습니다.", true);
    } finally {
        // 🌟 어떤 에러가 발생해도 로딩 스크린은 무조건 닫히도록 보장
        document.getElementById('loading-screen').classList.add('hidden');
        if(!uiTimerInterval) uiTimerInterval = setInterval(updateTimersUI, 1000);
    }
}

function initNewFeatures() {
    const headerInfo = document.getElementById('header-user-info');
    if (headerInfo) {
        headerInfo.classList.add('cursor-pointer', 'hover:bg-gray-800', 'transition');
        headerInfo.onclick = openProfileModal;
    }

    const pokedexView = document.getElementById('view-pokedex');
    if (pokedexView && !document.getElementById('market-marquee')) {
        pokedexView.insertAdjacentHTML('afterbegin', `
            <div id="market-marquee" class="w-full bg-gray-900 border border-yellow-700/50 rounded-lg p-2 mb-4 overflow-hidden relative flex items-center shadow-[0_0_10px_rgba(234,179,8,0.1)]">
                <span class="font-bold text-yellow-500 whitespace-nowrap z-10 bg-gray-900 pr-2">📈 오늘의 시세장:</span>
                <marquee id="market-ticker" class="text-sm text-gray-300 font-bold tracking-widest ml-2"></marquee>
            </div>
        `);
        updateMarketUI();
    }

    const battleView = document.getElementById('view-battle');
    if (battleView && !document.getElementById('battle-nav')) {
        const existingContent = battleView.innerHTML;
        battleView.innerHTML = `
            <div id="battle-nav" class="flex justify-center gap-2 mb-6">
                <button onclick="renderBattleSub('normal')" id="sub-battle-normal" class="px-4 py-2 rounded-lg font-bold bg-blue-600 text-white transition">⚔️ 트레이너 배틀</button>
                <button onclick="renderBattleSub('tower')" id="sub-battle-tower" class="px-4 py-2 rounded-lg font-bold bg-gray-700 text-gray-300 transition">🗼 무한 배틀 타워</button>
            </div>
            <div id="battle-content-normal" class="flex-col w-full">${existingContent}</div>
            <div id="battle-content-tower" class="flex-col w-full hidden">
                <div class="text-center mb-6">
                    <h2 class="text-3xl font-bold mb-2 text-purple-500">🗼 무한 배틀 타워 (<span id="tower-floor-txt">1</span>층)</h2>
                    <p class="text-gray-400">한 번 사용한 카드는 자정까지 쉴 수 없습니다. 다양한 카드를 조합해 한계에 도전하세요!</p>
                </div>
                <div class="bg-gray-800 rounded-xl p-6 border border-gray-600 shadow-lg mb-6">
                    <div class="flex justify-between items-center mb-4">
                        <h3 class="font-bold text-lg text-purple-400 flex items-center gap-2">선봉대 (3장) <span id="tower-power" class="text-sm font-normal text-yellow-400 bg-gray-900 px-2 py-0.5 rounded border border-yellow-700/50">예상 전투력: 0</span></h3>
                        <button onclick="clearTowerDeck()" class="bg-gray-700 hover:bg-gray-600 px-3 py-1 rounded text-sm transition">전체 해제</button>
                    </div>
                    <div class="grid grid-cols-3 gap-4" id="tower-deck-display"></div>
                </div>
                <div class="flex justify-center mb-8">
                    <button id="btn-start-tower" onclick="startTowerBattle()" class="bg-gradient-to-r from-purple-600 to-indigo-600 hover:from-purple-500 font-bold text-xl py-4 px-12 rounded-full shadow-[0_0_20px_rgba(168,85,247,0.5)] transform transition active:scale-95 disabled:opacity-50">등반 시작! (소진: <span id="tower-exhaust-txt">0</span>장)</button>
                </div>
                <div class="bg-gray-900 border border-gray-700 rounded-xl p-4 min-h-[200px] shadow-inner relative overflow-hidden">
                    <div class="text-center border-b border-gray-700 pb-2 mb-2 font-bold text-gray-500">타워 중계 로그</div>
                    <div id="tower-log" class="battle-log flex flex-col gap-2 text-sm">준비 완료. 층을 올라가세요!</div>
                </div>
            </div>
        `;
    }

    if (!document.getElementById('profile-modal')) {
        document.body.insertAdjacentHTML('beforeend', `
            <div id="profile-modal" class="fixed inset-0 z-[100] hidden bg-black/90 flex flex-col items-center justify-center p-4">
                <div class="bg-gray-800 border border-gray-600 rounded-xl w-full max-w-md p-6 flex flex-col relative shadow-2xl">
                    <button onclick="closeProfileModal()" class="absolute top-4 right-4 text-gray-400 hover:text-white text-3xl font-bold">&times;</button>
                    <h2 class="text-2xl font-bold mb-6 text-center text-white border-b border-gray-700 pb-2">⚙️ 내 정보 및 설정</h2>
                    <h3 class="font-bold text-yellow-400 mb-2">👤 아바타 변경 (보유 카드 기반)</h3>
                    <div class="flex items-center gap-4 bg-gray-900 p-3 rounded border border-gray-700 mb-6">
                        <img id="profile-current-avatar" src="" class="w-16 h-16 bg-gray-800 rounded-full border-2 border-blue-500 pixelated">
                        <button onclick="openAvatarSelector()" class="bg-blue-600 hover:bg-blue-500 text-sm font-bold py-2 px-4 rounded transition shadow">변경하기</button>
                    </div>
                    <h3 class="font-bold text-green-400 mb-2">💾 세이브 데이터 백업 및 복구</h3>
                    <p class="text-xs text-gray-400 mb-3">데이터가 유실되지 않도록 코드를 복사해 다른 곳에 저장해두세요.</p>
                    <div class="flex gap-2">
                        <button onclick="exportSaveData()" class="flex-1 bg-green-600 hover:bg-green-500 font-bold py-3 rounded transition shadow">코드 내보내기</button>
                        <button onclick="importSaveData()" class="flex-1 bg-red-600 hover:bg-red-500 font-bold py-3 rounded transition shadow">코드 불러오기</button>
                    </div>
                </div>
            </div>
            <div id="avatar-modal" class="fixed inset-0 z-[110] hidden bg-black/95 flex flex-col items-center justify-center p-4">
                <div class="bg-gray-800 border border-gray-600 rounded-xl w-full max-w-lg p-6 flex flex-col relative shadow-2xl">
                    <div class="flex justify-between items-center mb-4 border-b border-gray-700 pb-2">
                        <h2 class="text-xl font-bold text-white">아바타 선택</h2>
                        <button onclick="document.getElementById('avatar-modal').classList.add('hidden')" class="text-red-400 hover:text-red-300 font-bold">닫기</button>
                    </div>
                    <div id="avatar-grid" class="grid grid-cols-5 gap-3 max-h-[50vh] overflow-y-auto p-2 bg-gray-900 rounded border border-gray-700"></div>
                </div>
            </div>
        `);
    }

    const storeMenu = document.querySelector('#view-store .flex.justify-center');
    if (storeMenu && !document.getElementById('sub-store-decor')) {
        storeMenu.insertAdjacentHTML('beforeend', `<button onclick="renderStoreSub('decor')" id="sub-store-decor" class="px-4 py-2 rounded-lg font-bold bg-gray-700 text-gray-300 transition">🎨 슬리브 샵</button>`);
        document.getElementById('view-store').insertAdjacentHTML('beforeend', `<div id="store-content-decor" class="flex-col items-center w-full hidden max-w-4xl mx-auto"><div class="text-center mb-6"><h2 class="text-3xl font-bold text-pink-400">카드 슬리브 장착점</h2></div><div id="decor-grid" class="grid grid-cols-2 sm:grid-cols-4 gap-4 w-full"></div></div>`);
    }

    const craftContent = document.getElementById('store-content-craft');
    if (craftContent && !document.getElementById('recipe-craft-container')) {
        craftContent.insertAdjacentHTML('beforeend', `
            <div id="recipe-craft-container" class="w-full mt-8 bg-gray-800 p-6 rounded-xl border border-gray-600 text-center shadow-lg">
                <h3 class="text-xl font-bold text-yellow-400 mb-4">📜 특수 확정 연성 (비밀 레시피)</h3>
                <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 text-left">
                    <div class="bg-gray-900 p-4 rounded-lg border border-gray-700 shadow flex flex-col justify-between hover:border-yellow-500 transition">
                        <span class="font-bold text-white mb-2 text-lg">🔥 관동 스타터 세트</span>
                        <span class="text-xs text-gray-400 mb-4 block">조건: 이상해씨, 파이리, 꼬부기 1장씩 + 3,000🪙<br/>보상: 관동 스타터 최종 진화체 확정 (Rare 이상)</span>
                        <button onclick="craftSpecialRecipe('kanto')" class="bg-yellow-600 hover:bg-yellow-500 text-white font-bold py-2 rounded transition w-full shadow">연성하기</button>
                    </div>
                    <div class="bg-gray-900 p-4 rounded-lg border border-gray-700 shadow flex flex-col justify-between hover:border-blue-500 transition">
                        <span class="font-bold text-white mb-2 text-lg">⚡ 이브이즈의 진화</span>
                        <span class="text-xs text-gray-400 mb-4 block">조건: 이브이 카드 3장 + 2,000🪙<br/>보상: 이브이 진화체 포켓몬 확정 (Rare 이상)</span>
                        <button onclick="craftSpecialRecipe('eevee')" class="bg-blue-600 hover:bg-blue-500 text-white font-bold py-2 rounded transition w-full shadow">연성하기</button>
                    </div>
                </div>
            </div>
        `);
    }
}

// ==============================================
// 4. 레벨, 업적 및 시세(Market) 로직
// ==============================================
const MS_PER_DAY = 24 * 60 * 60 * 1000; 
const MS_PER_WEEK = 7 * MS_PER_DAY; 
const MS_PER_MONTH = 30 * MS_PER_DAY;

const QUESTS_DEF =[
    { id: 'd1', type: 'daily', title: '가벼운 손풀기', desc: '1팩 개봉하기', target: 1, action: 'packs', rewardC: 300, rewardT: 1 },
    { id: 'd2', type: 'daily', title: '팩 뜯기의 맛', desc: '10팩 개봉하기', target: 10, action: 'packs', rewardC: 1000, rewardT: 0 },
    { id: 'd3', type: 'daily', title: '재활용의 미학', desc: '중복 판매/거래 1회', target: 1, action: 'sell_trade', rewardC: 500, rewardT: 1 },
    { id: 'w1', type: 'weekly', title: '주간 개봉 달인', desc: '50팩 개봉하기', target: 50, action: 'packs', rewardC: 5000, rewardT: 3 },
    { id: 'w2', type: 'weekly', title: '거상 트레이너', desc: '판매/거래 10회 진행', target: 10, action: 'sell_trade', rewardC: 4000, rewardT: 2 },
    { id: 'm1', type: 'monthly', title: '도감의 지배자', desc: '고유 카드 100종 수집', target: 100, action: 'unique', rewardC: 20000, rewardT: 10 },
    { id: 'm2', type: 'monthly', title: '팩 찢는 기계', desc: '한 달간 200팩 개봉', target: 200, action: 'packs', rewardC: 30000, rewardT: 10 }
];

const ACHIEVEMENTS =[
    { id: 'a1', title: '초보 트레이너', desc: '팩 10회 개봉', req: 'packs', count: 10, rewardTitle: '초심자' },
    { id: 'a2', title: '팩 찢는 기계', desc: '팩 100회 개봉', req: 'packs', count: 100, rewardTitle: '거상' },
    { id: 'a3', title: '팩 파괴신', desc: '팩 500회 개봉', req: 'packs', count: 500, rewardTitle: '파괴신' },
    { id: 'a4', title: '관동 콜렉터', desc: '고유 카드 50종 수집', req: 'unique', count: 50, rewardTitle: '수집가' },
    { id: 'a5', title: '도감의 지배자', desc: '고유 카드 151종 수집', req: 'unique', count: 151, rewardTitle: '마스터' },
    { id: 'a6', title: '전국도감 완성', desc: '고유 카드 500종 수집', req: 'unique', count: 500, rewardTitle: '연구 박사' },
    { id: 'a7', title: '전투광', desc: '배틀 10회 참여', req: 'battles', count: 10, rewardTitle: '싸움꾼' },
    { id: 'a8', title: '챔피언 로드', desc: '배틀 50회 참여', req: 'battles', count: 50, rewardTitle: '챔피언' },
    { id: 'a9', title: '연금술사', desc: '합성 10회 진행', req: 'crafts', count: 10, rewardTitle: '연금술사' },
    { id: 'a10', title: '진리의 문', desc: '합성 50회 진행', req: 'crafts', count: 50, rewardTitle: '초월자' },
    { id: 'a11', title: '벼락부자', desc: '누적 10만 🪙 획득', req: 'coinsEarned', count: 100000, rewardTitle: '재벌' },
    { id: 'a12', title: '억만장자', desc: '누적 100만 🪙 획득', req: 'coinsEarned', count: 1000000, rewardTitle: '만수르' },
];

function getAvatarUrl(dexNum) {
    if (!dexNum || dexNum === 0) return 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/poke-ball.png';
    return `https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/${dexNum}.png`;
}

function updateLevelUI() {
    const isMax = gameState.level >= MAX_LEVEL; 
    const expN = getExpNeeded(gameState.level); 
    const p = isMax ? 100 : Math.min((gameState.exp / expN) * 100, 100);
    
    const infoBox = document.getElementById('header-user-info');
    if (infoBox) {
        let avImg = document.getElementById('header-avatar');
        if (!avImg) {
            infoBox.insertAdjacentHTML('afterbegin', `<img id="header-avatar" src="" class="absolute -left-10 top-1 w-10 h-10 pixelated bg-gray-800 rounded-full border border-gray-600">`);
            avImg = document.getElementById('header-avatar');
        }
        avImg.src = getAvatarUrl(gameState.cosmetics?.avatar);
    }
    
    document.getElementById('level-display').innerText = `Lv.${gameState.level}`; 
    document.getElementById('exp-text').innerText = isMax ? "MAX" : `${gameState.exp} / ${expN} EXP`; 
    document.getElementById('exp-bar').style.width = `${p}%`;
    
    const titleEl = document.getElementById('header-title'); 
    if(gameState.title) { 
        titleEl.innerText = gameState.title; 
        titleEl.classList.remove('hidden'); 
    } else { 
        titleEl.classList.add('hidden'); 
    }
}

function generateDailyMarket() {
    const today = new Date().toLocaleDateString('ko-KR');
    if (gameState.marketRates?.date === today) return;
    
    const types = ['Fire', 'Water', 'Grass', 'Lightning', 'Psychic', 'Fighting', 'Darkness', 'Metal', 'Colorless'];
    const rates = {};
    types.forEach(t => rates[t] = 1.0);
    
    let shuffled = [...types].sort(() => 0.5 - Math.random());
    rates[shuffled[0]] = 2.0; // 떡상
    rates[shuffled[1]] = 1.5; // 상승
    rates[shuffled[2]] = 0.5; // 떡락
    rates[shuffled[3]] = 0.7; // 하락
    
    gameState.marketRates = { date: today, rates };
    saveGame();
}

function updateMarketUI() {
    const ticker = document.getElementById('market-ticker');
    if (!ticker || !gameState.marketRates || !gameState.marketRates.rates) return;
    
    const tIcons = {'Fire':'🔥','Water':'💧','Grass':'🌿','Lightning':'⚡','Psychic':'🔮','Fighting':'✊','Darkness':'🌑','Metal':'⚙️','Colorless':'⚪'};
    let text = '';
    
    for(let t in gameState.marketRates.rates) {
        const rate = gameState.marketRates.rates[t];
        let color = rate > 1 ? 'text-green-400' : rate < 1 ? 'text-red-400' : 'text-gray-400';
        let arrow = rate > 1 ? '▲' : rate < 1 ? '▼' : '-';
        text += `<span class="mx-4">${tIcons[t]} ${t}: <span class="${color}">${arrow} ${(rate*100).toFixed(0)}%</span></span>`;
    }
    ticker.innerHTML = text;
}

function openProfileModal() {
    document.getElementById('profile-current-avatar').src = getAvatarUrl(gameState.cosmetics?.avatar);
    document.getElementById('profile-modal').classList.remove('hidden');
}
function closeProfileModal() { document.getElementById('profile-modal').classList.add('hidden'); }

function openAvatarSelector() {
    const grid = document.getElementById('avatar-grid');
    grid.innerHTML = `<div onclick="changeAvatar(0)" class="cursor-pointer border-2 ${gameState.cosmetics?.avatar===0?'border-yellow-500':'border-gray-700'} rounded p-2 hover:bg-gray-700 flex justify-center"><img src="${getAvatarUrl(0)}" class="w-10 h-10 pixelated"></div>`;
    
    const unlocked = new Set();
    Object.values(gameState.miniCardDB).forEach(c => { if(c.d) c.d.forEach(n => unlocked.add(n)); });
    
    [...unlocked].sort((a,b)=>a-b).forEach(num => {
        grid.insertAdjacentHTML('beforeend', `<div onclick="changeAvatar(${num})" class="cursor-pointer border-2 ${gameState.cosmetics?.avatar===num?'border-yellow-500':'border-gray-700'} rounded p-2 hover:bg-gray-700 flex justify-center"><img src="${getAvatarUrl(num)}" class="w-10 h-10 pixelated"></div>`);
    });
    
    document.getElementById('avatar-modal').classList.remove('hidden');
}

function changeAvatar(num) {
    gameState.cosmetics.avatar = num; saveGame(); updateLevelUI();
    document.getElementById('profile-current-avatar').src = getAvatarUrl(num);
    document.getElementById('avatar-modal').classList.add('hidden');
    playSound('flip');
}

function exportSaveData() {
    const data = btoa(encodeURIComponent(JSON.stringify(gameState)));
    if (navigator.clipboard && window.isSecureContext) {
        navigator.clipboard.writeText(data).then(() => showToast("백업 완료", "데이터 코드가 클립보드에 복사되었습니다.")).catch(() => prompt('아래 텍스트를 복사하세요:', data));
    } else {
        prompt('아래 텍스트를 복사하여 백업하세요:', data);
    }
}

function importSaveData() {
    const input = prompt('복사해둔 세이브 코드를 입력하세요:');
    if (!input) return;
    try {
        const parsed = JSON.parse(decodeURIComponent(atob(input)));
        if (parsed && parsed.currency !== undefined) {
            gameState = parsed; saveGame();
            showToast("복구 성공", "데이터가 복원되었습니다! 잠시 후 재시작됩니다.");
            setTimeout(() => location.reload(), 1500);
        } else throw new Error('Invalid Format');
    } catch(e) {
        showToast("복구 실패", "올바르지 않은 백업 코드입니다.", true);
    }
}

function getExpNeeded(lvl) { if(lvl >= MAX_LEVEL) return Infinity; return 500 + (lvl * lvl * 100); }
function addExp(amount) {
    if(isAdmin || gameState.level >= MAX_LEVEL) return; 
    gameState.exp += amount; 
    let expNeeded = getExpNeeded(gameState.level); 
    let leveledUp = false; let reward = 0;
    
    while (gameState.exp >= expNeeded && gameState.level < MAX_LEVEL) { 
        gameState.exp -= expNeeded; gameState.level++; reward += gameState.level * 500; 
        leveledUp = true; expNeeded = getExpNeeded(gameState.level); 
    }
    if(leveledUp) { 
        gameState.currency += reward; gameState.stats.coinsEarned += reward; playSound('jackpot'); 
        document.getElementById('lv-modal-num').innerText = gameState.level; 
        document.getElementById('lv-modal-reward').innerText = reward; 
        document.getElementById('levelup-modal').classList.remove('hidden'); 
        setTimeout(() => document.getElementById('levelup-content').classList.replace('scale-90','scale-100'), 50); 
        document.getElementById('levelup-content').style.opacity = '1'; 
    }
    updateLevelUI(); saveGame();
}

function closeLevelModal() { document.getElementById('levelup-modal').classList.add('hidden'); updateCurrencyUI(); }

function checkResets() {
    const now = Date.now(); let updated = false;
    
    if (!gameState.nextResets.daily) gameState.nextResets.daily = now + MS_PER_DAY; 
    if (!gameState.nextResets.weekly) gameState.nextResets.weekly = now + MS_PER_WEEK; 
    if (!gameState.nextResets.monthly) gameState.nextResets.monthly = now + MS_PER_MONTH;
    
    const today = new Date().toLocaleDateString('ko-KR');
    if (gameState.tower?.date !== today) {
        gameState.tower = { floor: 1, usedCards: [], date: today };
        updated = true;
    }
    
    const resetTypes = ['daily', 'weekly', 'monthly'];
    resetTypes.forEach(type => {
        if (now >= gameState.nextResets[type]) { 
            QUESTS_DEF.filter(q => q.type === type).forEach(q => { gameState.questProgress[q.id] = 0; gameState.questClaimed[q.id] = false; }); 
            gameState.nextResets[type] = now + (type==='daily'?MS_PER_DAY:type==='weekly'?MS_PER_WEEK:MS_PER_MONTH); 
            updated = true; 
        }
    }); 
    if (updated) saveGame();
}

function addQuestProgress(actionType, amount) {
    if(isAdmin) return; let progressed = false;
    QUESTS_DEF.forEach(q => { if (q.action === actionType) { gameState.questProgress[q.id] = (gameState.questProgress[q.id] || 0) + amount; progressed = true; } });
    if(actionType === 'unique') { const uCount = Object.keys(gameState.miniCardDB).length; QUESTS_DEF.filter(q => q.action === 'unique').forEach(q => { gameState.questProgress[q.id] = uCount; progressed = true; }); }
    if (progressed) saveGame();
}

function checkAchievements() {
    if(isAdmin) return; 
    const uCount = Object.keys(gameState.miniCardDB).length; let updated = false;
    ACHIEVEMENTS.forEach(a => {
        if(!gameState.achievements[a.id]) {
            let met = false;
            if(a.req === 'unique' && uCount >= a.count) met = true;
            else if(gameState.stats[a.req] >= a.count) met = true;
            if(met) {
                gameState.achievements[a.id] = true; updated = true; playSound('epic'); 
                showToast('🏆 업적 달성!', `[${a.title}] 칭호를 획득했습니다.`);
                if(!gameState.title) gameState.title = a.rewardTitle;
            }
        }
    }); 
    if(updated) saveGame();
}

function claimAttendance() { 
    if(Date.now() - gameState.lastAttendance < MS_PER_DAY) return; 
    playSound('reward'); gameState.lastAttendance = Date.now(); gameState.currency += 1000; 
    saveGame(); updateCurrencyUI(); updateTimersUI(); 
}

function claimQuest(id) { 
    const q = QUESTS_DEF.find(x => x.id === id); if (!q || gameState.questClaimed[id]) return; 
    playSound('reward'); gameState.questClaimed[id] = true; gameState.currency += (q.rewardC || 0); gameState.tickets += (q.rewardT || 0); 
    addExp((q.rewardC || 0) / 5); saveGame(); updateCurrencyUI(); renderQuests(); 
}

function renderQuests() {
    const qTypes =['daily', 'weekly', 'monthly'];
    qTypes.forEach(type => {
        const div = document.getElementById(`quests-${type}`); if (!div) return; div.innerHTML = '';
        QUESTS_DEF.filter(q => q.type === type).forEach(q => {
            const current = gameState.questProgress[q.id] || 0; const isClaimed = gameState.questClaimed[q.id]; 
            const isCompleted = current >= q.target; const progressPercent = Math.min((current / q.target) * 100, 100); 
            const rewardString = `${q.rewardC ? q.rewardC + '🪙' : ''} ${q.rewardT ? '+ 🎫x' + q.rewardT : ''}`;
            div.insertAdjacentHTML('beforeend', `<div class="bg-gray-800 border ${isClaimed ? 'border-gray-700 opacity-50' : 'border-gray-600'} rounded-xl p-4 flex flex-col justify-between shadow transition"><div class="w-full mb-3"><h3 class="font-bold text-white">${q.title}</h3><p class="text-xs text-gray-400 mb-2">${q.desc}</p><div class="w-full bg-gray-900 rounded-full h-2 border border-gray-700"><div class="bg-blue-500 h-2 rounded-full" style="width: ${progressPercent}%"></div></div></div><button onclick="claimQuest('${q.id}')" class="${isClaimed ? 'bg-gray-700 text-gray-500' : isCompleted ? 'bg-yellow-600 hover:bg-yellow-500 text-white animate-pulse' : 'bg-gray-700 text-gray-400'} font-bold py-2 px-4 rounded-lg w-full text-sm transition" ${isClaimed || !isCompleted ? 'disabled' : ''}>${isClaimed ? '완료' : rewardString}</button></div>`);
        });
    }); 
    updateTimersUI();
}

function updateTimersUI() {
    if(!currentUser) return; checkResets(); 
    const n = Date.now(); const d = MS_PER_DAY - (n - gameState.lastAttendance);
    const btn = document.getElementById('btn-attendance'); const t = document.getElementById('attendance-timer');
    if(d <= 0) { btn.disabled=false; btn.className="bg-green-600 hover:bg-green-500 transition font-bold py-2 px-6 rounded-lg shadow"; btn.innerText="1,000🪙 받기"; t.classList.add('hidden'); } 
    else { btn.disabled=true; btn.className="bg-gray-600 font-bold py-2 px-6 rounded-lg"; btn.innerText="대기중"; t.classList.remove('hidden'); t.innerText = `남은시간: ${formatTimeLeft(d)}`; }
    let hasQ = false; QUESTS_DEF.forEach(q => { if ((gameState.questProgress[q.id] || 0) >= q.target && !gameState.questClaimed[q.id]) hasQ = true; });
    const noti = document.getElementById('quest-noti'); 
    if (d <= 0 || hasQ) noti.classList.remove('hidden'); else noti.classList.add('hidden');
}

function renderQuestSub(t) { 
    document.getElementById('quest-content-quests').classList.toggle('hidden', t!=='quests'); 
    document.getElementById('quest-content-achieves').classList.toggle('hidden', t!=='achieves'); 
    document.getElementById('sub-quest-quests').className = t==='quests' ? "px-4 py-2 rounded-lg font-bold bg-blue-600 text-white transition" : "px-4 py-2 rounded-lg font-bold bg-gray-700 text-gray-300 transition"; 
    document.getElementById('sub-quest-achieves').className = t==='achieves' ? "px-4 py-2 rounded-lg font-bold bg-blue-600 text-white transition" : "px-4 py-2 rounded-lg font-bold bg-gray-700 text-gray-300 transition"; 
    if(t==='achieves') renderAchieves(); else renderQuests();
}

function renderAchieves() {
    const list = document.getElementById('achievements-list'); list.innerHTML = '';
    ACHIEVEMENTS.forEach(a => { const d = gameState.achievements[a.id]; list.insertAdjacentHTML('beforeend', `<div class="bg-gray-800 border ${d?'border-yellow-500 shadow-[0_0_15px_rgba(234,179,8,0.2)]':'border-gray-600'} p-4 rounded-xl flex justify-between items-center transition"><div class="${d?'opacity-100':'opacity-50'}"><h4 class="font-bold text-yellow-400">${a.title}</h4><p class="text-sm text-gray-400">${a.desc}</p></div>${d?'<span class="bg-yellow-600 px-3 py-1 text-xs rounded font-bold shadow">달성 완료</span>':''}</div>`); });
}

// ==============================================
// 5. 강화 및 카드 정보 (Enhancements)
// ==============================================
function getEnhanceStyle(lv) {
    if(lv===1) return 'ring-2 ring-green-400 shadow-[0_0_10px_#4ade80]';
    if(lv===2) return 'ring-2 ring-blue-400 shadow-[0_0_15px_#60a5fa]';
    if(lv===3) return 'ring-4 ring-purple-500 shadow-[0_0_20px_#a855f7]';
    if(lv===4) return 'ring-4 ring-red-500 shadow-[0_0_25px_#ef4444]';
    if(lv===5) return 'ring-4 ring-yellow-400 shadow-[0_0_30px_#facc15] animate-pulse';
    return '';
}

function enhanceCard(id) {
    const currentLv = gameState.enhancements[id] || 0;
    if (currentLv >= 5) return showToast('강화 불가', '이미 최대 레벨(MAX)입니다.', true);
    if (gameState.inventory[id] <= 1) return showToast('강화 불가', '강화 재료로 쓸 동일한 중복 카드가 필요합니다.', true);
    
    const cost = (currentLv + 1) * 1000;
    if (gameState.currency < cost) return showToast('강화 불가', `코인이 부족합니다. (${cost}🪙 필요)`, true);
    
    gameState.currency -= cost; gameState.inventory[id]--; gameState.enhancements[id] = currentLv + 1;
    saveGame(); updateCurrencyUI(); playSound('epic');
    showToast('✨ 초월 성공!', `[+${currentLv + 1}] 단계 강화에 성공했습니다!`);
    
    const dexNum = gameState.miniCardDB[id]?.d?.[0];
    if (dexNum) openPokemonModal(dexNum);
}

function getRarityGrade(rarity) { 
    if(!rarity) return 0; const r = rarity.toLowerCase(); 
    if (r.includes('secret')||r.includes('hyper')||r.includes('illustration')||r.includes('special')||r.includes('ultra')||r.includes('double')||r.includes('ex')||r.includes('v')) return 3; 
    if (r.includes('holo')||r.includes('rare')) return 2; 
    if (r.includes('uncommon')) return 1; return 0; 
}

// ==============================================
// 6. 상점 및 팩 개봉 로직
// ==============================================
function renderStoreSub(type) {
    const sTypes =['pack','daily','craft','decor'];
    sTypes.forEach(t => { 
        const el = document.getElementById(`store-content-${t}`);
        if(el) el.classList.toggle('hidden', t !== type); 
        const btn = document.getElementById(`sub-store-${t}`);
        if(btn) btn.className = t === type ? "px-4 py-2 rounded-lg font-bold bg-blue-600 text-white transition" : "px-4 py-2 rounded-lg font-bold bg-gray-700 text-gray-300 transition"; 
    });
    if(type === 'pack') renderStorePacks(); 
    else if(type === 'daily') renderDailyShop(); 
    else if(type === 'craft') renderCraft();
    else if(type === 'decor') renderDecorShop(); 
}

function renderStorePacks() {
    const grid = document.getElementById('store-grid'); grid.innerHTML = ''; 
    const s = (document.getElementById('search-store')?.value || '').toLowerCase().trim();
    document.getElementById('pity-display').innerText = `${gameState.pity} / 50`;
    
    if (!s) {
        grid.insertAdjacentHTML('beforeend', `
            <div class="col-span-1 sm:col-span-2 lg:col-span-3 xl:col-span-4 bg-gradient-to-r from-red-900 via-orange-900 to-red-900 border border-red-500 rounded-xl p-6 shadow-[0_0_20px_rgba(239,68,68,0.3)] flex flex-col md:flex-row items-center justify-between gap-6 mb-2 relative overflow-hidden group">
                <div class="absolute inset-0 bg-[url('https://tcg.pokemon.com/assets/img/global/tcg-card-back-2x.jpg')] opacity-10 bg-cover bg-center mix-blend-overlay group-hover:scale-105 transition-transform duration-1000"></div>
                <div class="relative z-10 text-center md:text-left">
                    <span class="bg-red-600 text-white text-xs font-bold px-2 py-1 rounded mb-2 inline-block animate-pulse">기간 한정 픽업</span>
                    <h3 class="text-2xl font-bold text-yellow-400 mb-1">🔥 관동의 화염 픽업 배너</h3>
                    <p class="text-sm text-gray-300">리자드론 및 '불꽃(Fire)' 속성 포켓몬의 등장 확률이 3배 상승합니다!</p>
                </div>
                <div class="relative z-10 flex gap-2 w-full md:w-auto">
                    <button onclick="buyPickupPack('sv3pt5', 1)" class="bg-yellow-600 hover:bg-yellow-500 font-bold py-3 px-6 rounded-lg shadow-lg text-white transition whitespace-nowrap flex-1 md:flex-none text-sm">1팩 (150🪙)</button>
                    <button onclick="buyPickupPack('sv3pt5', 10)" class="bg-red-600 hover:bg-red-500 font-bold py-3 px-6 rounded-lg shadow-lg text-white transition whitespace-nowrap flex-1 md:flex-none text-sm">10팩 (1500🪙)</button>
                </div>
            </div>
        `);
    }

    ALL_SETS.forEach(set => {
        if(s && !set.name.toLowerCase().includes(s) && !(set.series||'').toLowerCase().includes(s)) return;
        grid.insertAdjacentHTML('beforeend', `<div class="bg-gray-800 border border-gray-700 rounded-xl p-4 flex flex-col items-center shadow-lg group hover:border-gray-500 transition"><div class="h-24 w-full flex items-center justify-center mb-4 bg-gray-900 rounded-lg p-2"><img src="${set.images?.logo||''}" class="max-h-full max-w-full object-contain group-hover:scale-105 transition-transform" loading="lazy" /></div><h3 class="font-bold text-center text-sm mb-4 line-clamp-1">${set.name}</h3><div class="flex flex-col gap-2 w-full"><div class="flex gap-2"><button onclick="buyPack('${set.id}', '${set.images?.logo||''}', 1, 'coin')" class="bg-yellow-600 hover:bg-yellow-500 transition text-white text-sm font-bold py-2 flex-1 rounded shadow">1팩 (100🪙)</button><button onclick="buyPack('${set.id}', '${set.images?.logo||''}', 10, 'coin')" class="bg-blue-600 hover:bg-blue-500 transition text-white text-sm font-bold py-2 flex-1 rounded shadow">10팩 (1000🪙)</button></div><button onclick="buyPack('${set.id}', '${set.images?.logo||''}', 1, 'ticket')" class="bg-pink-600 hover:bg-pink-500 transition text-white text-sm font-bold py-2 w-full rounded shadow">🎫 티켓 1팩 개봉</button></div></div>`);
    });
}

function updatePackCoverUI(setId, logoUrl) {
    const pool = RUNTIME_CARD_DB[setId];
    if(!pool || pool.length === 0) return;
    const rares = pool.filter(c => getRarityGrade(c.rarity) >= 2);
    const coverCard = rares.length > 0 ? rares[Math.floor(Math.random() * rares.length)] : pool[0];
    const coverImg = coverCard.images?.large || coverCard.images?.small;
    const packTopBg = document.querySelector('.pack-top > div.absolute.inset-0');
    const packBottomBg = document.querySelector('.pack-bottom > div.absolute.inset-0');
    if(packTopBg && packBottomBg) {
        packTopBg.style.backgroundImage = `url('${coverImg}')`; packBottomBg.style.backgroundImage = `url('${coverImg}')`;
        packTopBg.style.opacity = '0.7'; packTopBg.style.mixBlendMode = 'hard-light'; packTopBg.style.backgroundSize = 'cover';
        packBottomBg.style.opacity = '0.7'; packBottomBg.style.mixBlendMode = 'hard-light'; packBottomBg.style.backgroundSize = 'cover';
    }
    document.getElementById('opening-pack-logo').src = logoUrl;
}

let currentPulledCards =[]; let cardsFlippedCount = 0; let packAnimT1, packAnimT2, cardT =[];

async function fetchSetCards(setId) {
    if(RUNTIME_CARD_DB[setId]) return true; 
    document.getElementById('loading-screen').classList.remove('hidden');
    try {
        const data = await fetchWithRetry(`${API_BASE}/cards?q=set.id:${setId}`);
        if(data && data.data && data.data.length > 0) { 
            RUNTIME_CARD_DB[setId] = data.data; 
            return true; 
        } 
    } catch(e) {
        console.error(e);
    } finally {
        document.getElementById('loading-screen').classList.add('hidden');
    }
    if(setId === 'sv3pt5') { RUNTIME_CARD_DB['sv3pt5'] = MOCK_CARDS; return true; } 
    return false; 
}

async function buyPack(setId, logoUrl, count, type) {
    const cost = count * 100;
    if(!isAdmin) { 
        if(type === 'ticket') { if(gameState.tickets < count) { showToast("구매 불가", "티켓이 부족합니다.", true); return; } gameState.tickets -= count; } 
        else { if(gameState.currency < cost) { showToast("구매 불가", "코인이 부족합니다.", true); return; } gameState.currency -= cost; } 
    }
    if(!(await fetchSetCards(setId))) { showToast("통신 오류", "서버 에러로 카드를 불러오지 못했습니다.", true); return; }
    
    playSound('buy'); gameState.stats.packs += count; addQuestProgress('packs', count); updateCurrencyUI();
    currentPulledCards =[]; cardsFlippedCount = 0; 
    const pool = RUNTIME_CARD_DB[setId]; const ultraPool = pool.filter(c => getRarityGrade(c.rarity) >= 3);
    
    for(let i=0; i<5*count; i++) {
        let rc;
        if(gameState.pity >= 49 && ultraPool.length > 0) { rc = ultraPool[Math.floor(Math.random()*ultraPool.length)]; gameState.pity = 0; } 
        else { rc = pool[Math.floor(Math.random()*pool.length)]; const g = getRarityGrade(rc.rarity); if(g >= 3) gameState.pity = 0; else gameState.pity++; }
        currentPulledCards.push(rc); gameState.inventory[rc.id] = (gameState.inventory[rc.id]||0)+1; 
        gameState.miniCardDB[rc.id] = {r:rc.rarity, d:rc.nationalPokedexNumbers, i:rc.images?.small, t: rc.types?.[0]||'Colorless'};
    }
    
    addQuestProgress('unique', 0); checkAchievements(); saveGame(); 
    updatePackCoverUI(setId, logoUrl);
    document.getElementById('btn-skip').classList.remove('hidden'); document.getElementById('pack-container').classList.remove('hidden'); 
    document.getElementById('pack-results').classList.add('hidden'); switchTab('opening');
}

async function buyPickupPack(setId, count) {
    const cost = count * 150;
    if(!isAdmin && gameState.currency < cost) { showToast("구매 불가", "코인이 부족합니다.", true); return; }
    if(!(await fetchSetCards(setId))) { showToast("통신 오류", "카드를 불러오지 못했습니다.", true); return; }
    
    if(!isAdmin) gameState.currency -= cost;
    playSound('buy'); gameState.stats.packs += count; addQuestProgress('packs', count); updateCurrencyUI();
    currentPulledCards =[]; cardsFlippedCount = 0; 
    
    const pool = RUNTIME_CARD_DB[setId]; let pickupPool = [];
    pool.forEach(c => {
        const t = c.types ? c.types[0] : 'Colorless'; let weight = 1;
        if (t === 'Fire') weight += 2; if (c.name.includes('Charizard')) weight += 5;
        for(let k=0; k<weight; k++) pickupPool.push(c);
    });
    
    const ultraPool = pickupPool.filter(c => getRarityGrade(c.rarity) >= 3);
    for(let i=0; i<5*count; i++) {
        let rc;
        if(gameState.pity >= 49 && ultraPool.length > 0) { rc = ultraPool[Math.floor(Math.random()*ultraPool.length)]; gameState.pity = 0; } 
        else { rc = pickupPool[Math.floor(Math.random()*pickupPool.length)]; const g = getRarityGrade(rc.rarity); if(g >= 3) gameState.pity = 0; else gameState.pity++; }
        currentPulledCards.push(rc); gameState.inventory[rc.id] = (gameState.inventory[rc.id]||0)+1; 
        gameState.miniCardDB[rc.id] = {r:rc.rarity, d:rc.nationalPokedexNumbers, i:rc.images?.small, t: rc.types?.[0]||'Colorless'};
    }
    
    addQuestProgress('unique', 0); checkAchievements(); saveGame(); 
    updatePackCoverUI(setId, 'https://images.pokemontcg.io/sv3pt5/logo.png');
    document.getElementById('btn-skip').classList.remove('hidden'); document.getElementById('pack-container').classList.remove('hidden'); 
    document.getElementById('pack-results').classList.add('hidden'); switchTab('opening');
}

function tearPack() { 
    document.getElementById('pack-container').classList.add('tear-animation'); playSound('tear'); 
    packAnimT1 = setTimeout(() => document.getElementById('hidden-cards').classList.add('cards-slide-up'), 500); 
    packAnimT2 = setTimeout(() => { document.querySelector('.pack-bottom').style.opacity='0'; showResults(false); }, 1500); 
}

function skipAnimation() { 
    clearTimeout(packAnimT1); clearTimeout(packAnimT2); cardT.forEach(t=>clearTimeout(t)); cardT=[]; 
    document.getElementById('pack-container').classList.add('hidden'); showResults(true); 
}

function getSleeveFilter() {
    const sleeveId = gameState.cosmetics?.currentSleeve || 'default';
    const sleeve = SLEEVES.find(s => s.id === sleeveId);
    return sleeve ? sleeve.filter : '';
}

function showResults(skip) {
    document.getElementById('pack-opening-area').classList.add('hidden'); document.getElementById('btn-skip').classList.add('hidden');
    const res = document.getElementById('pack-results'); res.classList.remove('hidden'); res.innerHTML = '';
    const delay = skip ? 0 : 50;
    
    currentPulledCards.forEach((c, idx) => {
        const g = getRarityGrade(c.rarity);
        cardT.push(setTimeout(() => {
            res.insertAdjacentHTML('beforeend', `<div class="perspective w-32 h-44 md:w-48 md:h-64 cursor-pointer group" onclick="flipCard(this, ${g})" data-flipped="false"><div class="preserve-3d transition-transform duration-500 w-full h-full relative card-inner rounded-xl shadow-lg"><div class="absolute inset-0 backface-hidden rounded-xl border-[2px] border-yellow-500 overflow-hidden"><img src="${CARD_BACK_URL}" class="w-full h-full object-cover rounded-xl" style="filter: ${getSleeveFilter()}" loading="lazy"></div><div class="absolute inset-0 backface-hidden rotate-y-180 rounded-xl bg-transparent border border-gray-700"><img src="${c.images?.small}" class="w-full h-full object-fill rounded-xl" loading="lazy"></div></div></div>`);
            if(skip) flipCard(res.lastElementChild, g, true);
        }, idx * delay));
    });
    if(!skip) cardT.push(setTimeout(() => document.getElementById('btn-flip-all').classList.remove('hidden'), currentPulledCards.length * delay + 100));
}

let autoReturnTimer = null; 

function flipCard(el, g, mute=false) {
    if(el.getAttribute('data-flipped') === "true") return; el.setAttribute('data-flipped', "true"); 
    const inner = el.querySelector('.card-inner'); inner.classList.add('rotate-y-180');
    if(!mute) { if(g >= 3) { playSound('jackpot'); createConfetti(); inner.style.boxShadow = "0 0 30px #f0f"; } else if(g===2) { playSound('rare'); inner.style.boxShadow = "0 0 20px #fd0"; } else playSound('flip'); } 
    else { if(g >= 3) inner.style.boxShadow = "0 0 30px #f0f"; else if(g===2) inner.style.boxShadow = "0 0 20px #fd0"; }
    cardsFlippedCount++; 
    if(cardsFlippedCount >= currentPulledCards.length) { document.getElementById('btn-flip-all').classList.add('hidden'); clearTimeout(autoReturnTimer); autoReturnTimer = setTimeout(()=>switchTab('store'), 3000); }
}
function flipAllCards() { document.querySelectorAll('#pack-results > div').forEach((el,i)=>setTimeout(()=>flipCard(el, getRarityGrade(currentPulledCards[i].rarity)), i*30)); document.getElementById('btn-flip-all').classList.add('hidden'); }
function seededRandom(seed) { let x = Math.sin(seed++) * 10000; return x - Math.floor(x); }

function generateDailyShop() {
    const today = new Date().toLocaleDateString('ko-KR'); 
    if(gameState.lastDailyDate === today && gameState.dailyShop.length > 0) return;
    const pool =[]; for(let key in RUNTIME_CARD_DB) pool.push(...RUNTIME_CARD_DB[key]); if(pool.length === 0) return;
    let seed = parseInt(today.replace(/[^0-9]/g, '')); gameState.dailyShop =[];
    for(let i=0; i<5; i++) { 
        let c = pool[Math.floor(seededRandom(seed++) * pool.length)]; 
        gameState.dailyShop.push({ id: c.id, img: c.images?.small, r: c.rarity, t: c.types?.[0]||'Colorless', bought: false, price: getRarityGrade(c.rarity)===3 ? 15000 : getRarityGrade(c.rarity)===2 ? 5000 : 2000 }); 
    }
    gameState.lastDailyDate = today; saveGame();
}

function renderDailyShop() {
    const g = document.getElementById('daily-shop-grid'); g.innerHTML = '';
    gameState.dailyShop.forEach((item, i) => { g.insertAdjacentHTML('beforeend', `<div class="bg-gray-900 border ${item.bought?'border-gray-700 opacity-50':'border-yellow-500 shadow-[0_0_10px_rgba(234,179,8,0.2)]'} p-4 rounded-xl flex flex-col items-center"><img src="${item.img}" class="h-48 rounded shadow-lg mb-4" loading="lazy"><button onclick="buyDailyItem(${i})" class="w-full font-bold py-2 rounded transition ${item.bought?'bg-gray-700 text-gray-500':'bg-yellow-600 hover:bg-yellow-500 text-white'}" ${item.bought?'disabled':''}>${item.bought?'품절':item.price+'🪙'}</button></div>`); });
}

function buyDailyItem(idx) {
    const item = gameState.dailyShop[idx]; 
    if(item.bought || (!isAdmin && gameState.currency < item.price)) { showToast("구매 불가", "재화가 부족하거나 이미 구매했습니다.", true); return; }
    if(!isAdmin) gameState.currency -= item.price; item.bought = true;
    gameState.inventory[item.id] = (gameState.inventory[item.id]||0)+1; 
    if(!gameState.miniCardDB[item.id]) gameState.miniCardDB[item.id] = {r:item.r, d:[], i:item.img, t: item.t||'Colorless'};
    addQuestProgress('unique', 0); checkAchievements(); playSound('reward'); updateCurrencyUI(); saveGame(); renderDailyShop(); showToast('구매 완료!', '인벤토리에 추가되었습니다.');
}

let craftMats =[];
function renderCraft() { updateCraftUI(); }
function updateCraftUI() {
    const slots = document.getElementById('craft-slots'); slots.innerHTML = ''; document.getElementById('craft-count').innerText = craftMats.length;
    for(let i=0; i<10; i++) { 
        if(craftMats[i]) slots.insertAdjacentHTML('beforeend', `<img src="${gameState.miniCardDB[craftMats[i]].i}" class="w-full rounded cursor-pointer border border-red-500" onclick="removeCraftMat(${i})">`); 
        else slots.insertAdjacentHTML('beforeend', `<div class="w-full aspect-[63/88] border border-gray-600 border-dashed rounded bg-gray-800 flex justify-center items-center text-2xl text-gray-600 cursor-pointer hover:bg-gray-700 transition" onclick="openSelectorForCraft()">+</div>`); 
    }
    const btn = document.getElementById('btn-craft'); 
    if(craftMats.length === 10) { btn.disabled = false; btn.className = "w-full bg-green-600 hover:bg-green-500 text-white font-bold py-3 rounded-lg shadow-lg transition transform active:scale-95 animate-pulse"; btn.innerText = "연성 시작!"; } 
    else { btn.disabled = true; btn.className = "w-full bg-gray-600 text-gray-400 font-bold py-3 rounded-lg cursor-not-allowed"; btn.innerText = "재료 부족"; }
}

function autoFillCraft() {
    for(let id in gameState.inventory) {
        if(craftMats.length >= 10) break;
        let qty = gameState.inventory[id]; let used = craftMats.filter(x=>x===id).length; let avail = qty - used - 1; 
        if(avail > 0 && getRarityGrade(gameState.miniCardDB[id].r) <= 1) { for(let i=0; i<avail && craftMats.length < 10; i++) craftMats.push(id); }
    } updateCraftUI();
}
function removeCraftMat(idx) { craftMats.splice(idx, 1); updateCraftUI(); }

function executeCraft() {
    if(craftMats.length < 10) return; playSound('tear');
    for (let id of craftMats) { if (gameState.inventory[id] > 0) gameState.inventory[id]--; } craftMats =[]; gameState.stats.crafts++;
    const pool =[]; for(let key in RUNTIME_CARD_DB) pool.push(...RUNTIME_CARD_DB[key]);
    if(pool.length === 0) { showToast("시스템 오류", "데이터가 없습니다.", true); return; }
    
    const isUltra = Math.random() < 0.2; const tg = isUltra ? 3 : 2; const tgPool = pool.filter(c => getRarityGrade(c.rarity) === tg);
    let res = tgPool[Math.floor(Math.random()*tgPool.length)]; if (!res) res = pool[Math.floor(Math.random()*pool.length)];
    
    gameState.inventory[res.id] = (gameState.inventory[res.id]||0)+1; gameState.miniCardDB[res.id] = {r:res.rarity, d:res.nationalPokedexNumbers, i:res.images?.small, t: res.types?.[0]||'Colorless'};
    addQuestProgress('unique', 0); saveGame(); checkAchievements(); updateCraftUI(); 
    if(isUltra) { playSound('jackpot'); createConfetti(); } else playSound('rare');
    showToast("✨ 연성 성공!", `[${res.rarity}] 등급 획득!`);
}

function hasCardByDex(dexNum) { return Object.keys(gameState.inventory).find(id => gameState.inventory[id] > 0 && gameState.miniCardDB[id]?.d?.includes(dexNum)); }
function craftSpecialRecipe(type) {
    if(type === 'kanto') {
        const bulba = hasCardByDex(1); const char = hasCardByDex(4); const squirt = hasCardByDex(7);
        if(!bulba || !char || !squirt) { showToast("연성 실패", "이상해씨, 파이리, 꼬부기 카드가 모두 필요합니다.", true); return; }
        if(!isAdmin && gameState.currency < 3000) { showToast("연성 실패", "코인이 부족합니다.", true); return; }
        if(!isAdmin) gameState.currency -= 3000;
        gameState.inventory[bulba]--; gameState.inventory[char]--; gameState.inventory[squirt]--;
    } else if (type === 'eevee') {
        const eevees = Object.keys(gameState.inventory).filter(id => gameState.inventory[id] > 0 && gameState.miniCardDB[id]?.d?.includes(133));
        let totalEevee = eevees.reduce((sum, id) => sum + gameState.inventory[id], 0);
        if(totalEevee < 3) { showToast("연성 실패", "이브이 카드가 3장 필요합니다.", true); return; }
        if(!isAdmin && gameState.currency < 2000) { showToast("연성 실패", "코인이 부족합니다.", true); return; }
        if(!isAdmin) gameState.currency -= 2000;
        let needed = 3; eevees.forEach(id => { while(needed > 0 && gameState.inventory[id] > 0) { gameState.inventory[id]--; needed--; } });
    }
    playSound('tear'); gameState.stats.crafts++;
    const pool = []; for(let key in RUNTIME_CARD_DB) pool.push(...RUNTIME_CARD_DB[key]);
    let rewardPool = pool.filter(c => getRarityGrade(c.rarity) >= 3);
    if (type === 'eevee') rewardPool = rewardPool.filter(c => c.name.includes('Vaporeon') || c.name.includes('Jolteon') || c.name.includes('Flareon') || c.name.includes('Espeon') || c.name.includes('Umbreon') || c.name.includes('Sylveon'));
    if (type === 'kanto') rewardPool = rewardPool.filter(c => c.name.includes('Venusaur') || c.name.includes('Charizard') || c.name.includes('Blastoise'));
    if (rewardPool.length === 0) rewardPool = pool.filter(c => getRarityGrade(c.rarity) >= 2);
    
    const res = rewardPool[Math.floor(Math.random() * rewardPool.length)];
    gameState.inventory[res.id] = (gameState.inventory[res.id]||0)+1; 
    gameState.miniCardDB[res.id] = {r:res.rarity, d:res.nationalPokedexNumbers, i:res.images?.small, t: res.types?.[0]||'Colorless'};
    addQuestProgress('unique', 0); saveGame(); checkAchievements(); updateCraftUI(); updateCurrencyUI();
    playSound('jackpot'); createConfetti(); showToast("✨ 특별 연성 성공!", `[${res.name}] 획득!`);
}

// ==============================================
// 도감 및 판매
// ==============================================
function renderPokedex() {
    const grid = document.getElementById('pokedex-grid'); grid.innerHTML = ''; 
    const gen = parseInt(document.getElementById('gen-select').value); 
    const start =[1,152,252,387,494,650,722,810,906][gen]; const end =[151,251,386,493,649,721,809,905,1025][gen];
    const s = document.getElementById('search-pokedex').value.trim(); const filter = document.getElementById('filter-pokedex').value;
    const owned = new Set(); Object.values(gameState.miniCardDB).forEach(c => { if(c.d) c.d.forEach(n => owned.add(n)); });
    
    let genCount = 0;
    for(let i=start; i<=end; i++) {
        const isO = isAdmin || owned.has(i); if(isO) genCount++;
        if(filter==='owned'&&!isO) continue; if(filter==='unowned'&&isO) continue; if(s!==''&&i.toString()!==s) continue;
        grid.insertAdjacentHTML('beforeend', `<div onclick="${isO?`openPokemonModal(${i})`:`showToast('도감 조회', '아직 획득하지 못한 카드입니다.', true)`}" class="flex flex-col items-center p-2 bg-gray-800 rounded-lg border ${isO?'border-green-500/50 cursor-pointer hover:bg-gray-700':'border-gray-700 opacity-40'} transition"><img src="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/${i}.png" class="w-12 h-12 pixelated" loading="lazy"><span class="text-xs font-bold mt-1">No.${i}</span></div>`);
    }
    const pct = Math.floor((genCount / (end-start+1))*100); 
    document.getElementById('dex-progress-bar').style.width = pct+'%'; document.getElementById('dex-progress-text').innerText = `${genCount} / ${end-start+1} (${pct}%)`;
}

function sellDuplicates() { 
    let e=0, c=0; 
    for(let id in gameState.inventory) { 
        if(gameState.inventory[id]>1) { 
            let sell = gameState.inventory[id]-1; 
            const card = gameState.miniCardDB[id];
            const grade = card ? getRarityGrade(card.r) : 0;
            const type = card?.t || 'Colorless';
            const rate = (gameState.marketRates && gameState.marketRates.rates && gameState.marketRates.rates[type]) ? gameState.marketRates.rates[type] : 1;
            
            const basePrice = (grade * 10 + 10);
            e += Math.floor(sell * basePrice * rate); 
            c += sell; 
            gameState.inventory[id]=1; 
        } 
    } 
    if(c===0) { showToast("판매 안내", "현재 판매할 중복 카드가 없습니다.", true); return; }
    playSound('reward'); gameState.currency += e; gameState.stats.coinsEarned += e; 
    addQuestProgress('sell_trade', c); checkAchievements(); saveGame(); updateCurrencyUI(); renderPokedex(); 
    showToast("일괄 판매 완료", `시세가 적용되어 총 +${e}🪙 획득했습니다!`); 
}

// ==============================================
// 6. 배틀 및 배틀 타워 로직
// ==============================================
function renderBattleSub(type) {
    const normal = document.getElementById('battle-content-normal');
    const tower = document.getElementById('battle-content-tower');
    if (normal) normal.classList.toggle('hidden', type !== 'normal');
    if (tower) tower.classList.toggle('hidden', type !== 'tower');
    
    const btnNormal = document.getElementById('sub-battle-normal');
    const btnTower = document.getElementById('sub-battle-tower');
    if (btnNormal) btnNormal.className = type === 'normal' ? "px-4 py-2 rounded-lg font-bold bg-blue-600 text-white transition" : "px-4 py-2 rounded-lg font-bold bg-gray-700 text-gray-300 transition";
    if (btnTower) btnTower.className = type === 'tower' ? "px-4 py-2 rounded-lg font-bold bg-purple-600 text-white transition" : "px-4 py-2 rounded-lg font-bold bg-gray-700 text-gray-300 transition";
    
    if(type === 'normal') renderBattle(); else renderTower();
}

function renderBattle() {
    const d = document.getElementById('battle-deck-display'); d.innerHTML = ''; let totalPower = 0; 
    gameState.battleDeck.forEach((id, idx) => { 
        if(id && gameState.miniCardDB[id]) {
            const eLv = gameState.enhancements[id] || 0;
            d.insertAdjacentHTML('beforeend', `<div class="relative ${getEnhanceStyle(eLv)}"><img src="${gameState.miniCardDB[id].i}" class="w-full rounded shadow border border-blue-500 cursor-pointer hover:scale-105 transition" onclick="openDeckEditor(${idx}, 'normal')" loading="lazy">${eLv>0?`<span class="absolute bottom-1 right-1 bg-yellow-500 text-black text-[10px] px-1 font-bold rounded">+${eLv}</span>`:''}</div>`); 
            totalPower += Math.floor((getRarityGrade(gameState.miniCardDB[id].r) * 50 + 25) * (1 + eLv * 0.2)); 
        } else {
            if (id) gameState.battleDeck[idx] = null;
            d.insertAdjacentHTML('beforeend', `<div class="w-full aspect-[63/88] border border-gray-600 border-dashed rounded bg-gray-900 cursor-pointer hover:bg-gray-700 transition flex items-center justify-center text-gray-500 text-2xl" onclick="openDeckEditor(${idx}, 'normal')">+</div>`); 
        }
    });
    document.getElementById('deck-power').innerText = `예상 전투력: ${totalPower}`;
    const today = new Date().toLocaleDateString('ko-KR'); 
    if(gameState.lastBattleDate !== today) { gameState.battlesToday = 0; gameState.lastBattleDate = today; saveGame(); }
    document.getElementById('battle-count-txt').innerText = 3 - gameState.battlesToday;
    document.getElementById('btn-start-battle').disabled = (gameState.battlesToday >= 3 || gameState.battleDeck.includes(null));
}

function renderTower() {
    const d = document.getElementById('tower-deck-display'); if(!d) return; d.innerHTML = ''; let totalPower = 0; 
    gameState.towerDeck.forEach((id, idx) => { 
        if(id && gameState.miniCardDB[id]) {
            const eLv = gameState.enhancements[id] || 0;
            d.insertAdjacentHTML('beforeend', `<div class="relative ${getEnhanceStyle(eLv)}"><img src="${gameState.miniCardDB[id].i}" class="w-full rounded shadow border border-purple-500 cursor-pointer hover:scale-105 transition" onclick="openDeckEditor(${idx}, 'tower')" loading="lazy">${eLv>0?`<span class="absolute bottom-1 right-1 bg-yellow-500 text-black text-[10px] px-1 font-bold rounded">+${eLv}</span>`:''}</div>`); 
            totalPower += Math.floor((getRarityGrade(gameState.miniCardDB[id].r) * 50 + 25) * (1 + eLv * 0.2));
        } else {
            if (id) gameState.towerDeck[idx] = null;
            d.insertAdjacentHTML('beforeend', `<div class="w-full aspect-[63/88] border border-gray-600 border-dashed rounded bg-gray-900 cursor-pointer hover:bg-gray-700 transition flex items-center justify-center text-gray-500 text-2xl" onclick="openDeckEditor(${idx}, 'tower')">+</div>`); 
        }
    });
    document.getElementById('tower-power').innerText = `예상 전투력: ${totalPower}`;
    document.getElementById('tower-floor-txt').innerText = gameState.tower.floor;
    document.getElementById('tower-exhaust-txt').innerText = gameState.tower.usedCards.length;
    document.getElementById('btn-start-tower').disabled = gameState.towerDeck.includes(null);
}

function getTypeAdvantage(my, npc) {
    const chart = {
        'Fire': { strong: ['Grass', 'Metal'], weak: ['Water'] }, 'Water': { strong: ['Fire', 'Fighting'], weak: ['Grass', 'Lightning'] },
        'Grass': { strong: ['Water', 'Fighting'], weak: ['Fire'] }, 'Lightning': { strong: ['Water', 'Colorless'], weak: ['Fighting'] },
        'Psychic': { strong: ['Fighting'], weak: ['Darkness'] }, 'Fighting': { strong: ['Colorless', 'Lightning', 'Darkness'], weak: ['Psychic'] },
        'Darkness': { strong: ['Psychic'], weak: ['Fighting'] }, 'Metal': { strong: ['Water'], weak: ['Fire'] }, 'Colorless': { strong: [], weak: ['Fighting'] }
    };
    if (chart[my] && chart[my].strong.includes(npc)) return 1.5;
    if (chart[my] && chart[my].weak.includes(npc)) return 0.8; return 1.0;
}

const tIcons = {'Fire':'🔥','Water':'💧','Grass':'🌿','Lightning':'⚡','Psychic':'🔮','Fighting':'✊','Darkness':'🌑','Metal':'⚙️','Colorless':'⚪'};
const npcTypes = ['Fire', 'Water', 'Grass', 'Lightning', 'Psychic', 'Fighting', 'Darkness'];

function startBattle() {
    if(gameState.battlesToday >= 3 || gameState.battleDeck.includes(null)) return;
    gameState.battlesToday++; document.getElementById('btn-start-battle').disabled = true;
    const log = document.getElementById('battle-log'); log.innerHTML = '<div class="text-yellow-400 mb-2 font-bold border-b border-gray-700 pb-2">⚔️ 배틀 개시! (타입 상성 적용)</div>';
    let myWins = 0; let round = 0;
    
    let inter = setInterval(() => {
        if(round >= 6) {
            clearInterval(inter); gameState.stats.battles++; checkAchievements();
            if(myWins >= 3) { log.innerHTML += `<div class="text-green-400 font-bold mt-4 text-lg">🎉 배틀 승리! (보상: 1000🪙)</div>`; gameState.currency += 1000; gameState.stats.coinsEarned += 1000; playSound('jackpot'); } 
            else { log.innerHTML += `<div class="text-red-400 font-bold mt-4 text-lg">💀 배틀 패배... (보상: 100🪙)</div>`; gameState.currency += 100; gameState.stats.coinsEarned += 100; playSound('reward'); }
            saveGame(); updateCurrencyUI(); renderBattle(); return;
        }
        const myCard = gameState.miniCardDB[gameState.battleDeck[round]]; 
        const myType = myCard.t || 'Colorless'; const npcType = npcTypes[Math.floor(Math.random()*npcTypes.length)];
        const eLv = gameState.enhancements[gameState.battleDeck[round]] || 0;
        
        const baseCP = getRarityGrade(myCard.r)*50 + Math.floor(Math.random()*50);
        const adv = getTypeAdvantage(myType, npcType); const isCrit = Math.random() < 0.15;
        const myCP = Math.floor(baseCP * adv * (isCrit ? 1.5 : 1) * (1 + eLv * 0.2));
        const npcCP = Math.floor(Math.random()*150);
        
        const win = myCP > npcCP; if(win) myWins++;
        let advText = adv > 1 ? '<span class="text-green-400 text-xs ml-1">(상성 유리)</span>' : adv < 1 ? '<span class="text-red-400 text-xs ml-1">(상성 불리)</span>' : '';
        let critText = isCrit ? `<span class="text-yellow-400 font-bold ml-1 text-xs">(💥크리!)</span> ` : '';
        log.innerHTML += `<div class="${win?'text-blue-300':'text-gray-400'}">R${round+1}: 내 ${tIcons[myType]} CP ${myCP} ${advText}${critText}<br/>vs NPC ${tIcons[npcType]} CP ${npcCP} -> <b>${win?'승리!':'패배'}</b></div>`;
        log.scrollTop = log.scrollHeight; round++; playSound('flip');
    }, 800);
}

function startTowerBattle() {
    if(gameState.towerDeck.includes(null)) return;
    document.getElementById('btn-start-tower').disabled = true;
    const log = document.getElementById('tower-log'); 
    log.innerHTML = `<div class="text-purple-400 mb-2 font-bold border-b border-gray-700 pb-2">🗼 타워 ${gameState.tower.floor}층 도전!</div>`;
    
    let myWins = 0; let round = 0;
    let inter = setInterval(() => {
        if(round >= 3) {
            clearInterval(inter); 
            gameState.tower.usedCards.push(...gameState.towerDeck); gameState.towerDeck = Array(3).fill(null);
            
            if(myWins >= 2) { 
                const reward = gameState.tower.floor * 200;
                log.innerHTML += `<div class="text-green-400 font-bold mt-4 text-lg">🎉 ${gameState.tower.floor}층 돌파! (보상: ${reward}🪙)</div>`; 
                gameState.currency += reward; gameState.stats.coinsEarned += reward; gameState.tower.floor++; playSound('jackpot'); 
            } else { 
                log.innerHTML += `<div class="text-red-400 font-bold mt-4 text-lg">💀 등반 실패... 사용된 덱은 내일 다시 쓸 수 있습니다.</div>`; playSound('reward'); 
            }
            saveGame(); updateCurrencyUI(); renderTower(); return;
        }
        const myCard = gameState.miniCardDB[gameState.towerDeck[round]]; 
        const myType = myCard.t || 'Colorless'; const npcType = npcTypes[Math.floor(Math.random()*npcTypes.length)];
        const eLv = gameState.enhancements[gameState.towerDeck[round]] || 0;
        
        const baseCP = getRarityGrade(myCard.r)*50 + Math.floor(Math.random()*50);
        const adv = getTypeAdvantage(myType, npcType); const isCrit = Math.random() < 0.15;
        const myCP = Math.floor(baseCP * adv * (isCrit ? 1.5 : 1) * (1 + eLv * 0.2));
        const npcCP = Math.floor(100 + (gameState.tower.floor * 30) + Math.random()*50);
        
        const win = myCP > npcCP; if(win) myWins++;
        let advText = adv > 1 ? '<span class="text-green-400 text-xs ml-1">(유리)</span>' : adv < 1 ? '<span class="text-red-400 text-xs ml-1">(불리)</span>' : '';
        let critText = isCrit ? `<span class="text-yellow-400 font-bold ml-1 text-xs">(💥크리)</span> ` : '';
        log.innerHTML += `<div class="${win?'text-purple-300':'text-gray-400'}">선봉 ${round+1}: 내 ${tIcons[myType]} CP ${myCP} ${advText}${critText}<br/>vs NPC ${tIcons[npcType]} CP ${npcCP} -> <b>${win?'격파!':'패배'}</b></div>`;
        log.scrollTop = log.scrollHeight; round++; playSound('flip');
    }, 800);
}

// ==============================================
// 7. 인벤토리 셀렉터 공용 모달
// ==============================================
let selectorCallback = null; let currentSelectorMode = null; 
function getCardSortValue(id) {
    const c = gameState.miniCardDB[id]; if (!c) return 0;
    const r = getRarityGrade(c.r); const dex = c.d && c.d.length > 0 ? c.d[0] : 9999;
    return (r * 10000) - dex; 
}
function openSelectorModal(cb, mode = 'normal') {
    selectorCallback = cb; currentSelectorMode = mode;
    const grid = document.getElementById('selector-grid'); grid.innerHTML = '';
    let keys = Object.keys(gameState.inventory);
    if(mode === 'craft' || mode === 'auction') keys = keys.filter(id => gameState.inventory[id] > 1);
    keys.sort((a, b) => getCardSortValue(b) - getCardSortValue(a)); 
    keys.forEach(id => {
        if(gameState.miniCardDB[id]) {
            const isExhausted = mode === 'tower' && gameState.tower.usedCards.includes(id);
            const eLv = gameState.enhancements[id] || 0;
            grid.insertAdjacentHTML('beforeend', `<div class="relative"><img src="${gameState.miniCardDB[id].i}" class="w-full rounded cursor-pointer transition shadow ${isExhausted ? 'opacity-30 grayscale' : 'hover:border-2 border-blue-500'}" onclick="selectCardFromModal('${id}')" loading="lazy">${eLv>0?`<span class="absolute bottom-1 right-1 bg-yellow-500 text-black text-[10px] px-1 font-bold rounded">+${eLv}</span>`:''}${isExhausted?`<span class="absolute top-1/2 left-1/2 transform -translate-x-1/2 -translate-y-1/2 text-red-500 font-bold bg-black/80 px-2 py-1 rounded text-xs whitespace-nowrap">휴식중</span>`:''}</div>`);
        }
    }); 
    document.getElementById('deck-modal').classList.remove('hidden');
}
function closeSelectorModal() { document.getElementById('deck-modal').classList.add('hidden'); selectorCallback = null; }
function selectCardFromModal(id) { 
    if (currentSelectorMode === 'tower' && gameState.tower.usedCards.includes(id)) { return showToast("선택 불가", "오늘 타워에서 이미 체력을 모두 소진한 카드입니다.", true); }
    if(selectorCallback) selectorCallback(id); closeSelectorModal(); 
}

function openBinderEditor(idx) { openSelectorModal((id) => { gameState.binder[idx] = id; saveGame(); renderBinder(); }, 'binder'); }
function openDeckEditor(idx, mode) { 
    if(mode === 'normal') openSelectorModal((id) => { gameState.battleDeck[idx] = id; saveGame(); renderBattle(); }, 'normal'); 
    else openSelectorModal((id) => { gameState.towerDeck[idx] = id; saveGame(); renderTower(); }, 'tower');
}
function clearDeck() { gameState.battleDeck = Array(6).fill(null); saveGame(); renderBattle(); }
function clearTowerDeck() { gameState.towerDeck = Array(3).fill(null); saveGame(); renderTower(); }
function openSelectorForCraft() { openSelectorModal((id) => { craftMats.push(id); updateCraftUI(); }, 'craft'); }
function openSelectorForAuction() { openSelectorModal((id) => { document.getElementById('auction-sel-preview').innerHTML = `<img src="${gameState.miniCardDB[id].i}" class="h-full object-contain" data-id="${id}">`; }, 'auction'); }

// ==============================================
// 8. 소셜, 경매장, 친구, 랭킹
// ==============================================
function renderSocialSub(t) {
    const socTypes =['binder','auction','friends'];
    socTypes.forEach(x => { 
        document.getElementById(`social-content-${x}`).classList.toggle('hidden', x!==t); 
        document.getElementById(`sub-social-${x}`).className = x===t ? "px-4 py-2 rounded-lg font-bold bg-blue-600 text-white transition" : "px-4 py-2 rounded-lg font-bold bg-gray-700 text-gray-300 transition"; 
    }); 
    if(t==='binder') renderBinder(); else if(t==='auction') renderAuction(); else if(t==='friends') renderFriends();
}
function renderBinder() {
    document.getElementById('binder-username').innerText = `${gameState.title ? '['+gameState.title+'] ' : ''}${currentUser}의 바인더`;
    const g = document.getElementById('binder-grid'); g.innerHTML = '';
    gameState.binder.forEach((id, i) => { 
        if(id && gameState.miniCardDB[id]) {
            const eLv = gameState.enhancements[id] || 0;
            g.insertAdjacentHTML('beforeend', `<div class="relative ${getEnhanceStyle(eLv)}"><img src="${gameState.miniCardDB[id].i}" class="w-full rounded shadow hover:scale-105 transition cursor-pointer" onclick="openBinderEditor(${i})" loading="lazy">${eLv>0?`<span class="absolute bottom-1 right-1 bg-yellow-500 text-black text-[10px] px-1 font-bold rounded">+${eLv}</span>`:''}</div>`); 
        } else g.insertAdjacentHTML('beforeend', `<div class="w-full aspect-[63/88] bg-gray-900 border border-gray-700 rounded flex items-center justify-center text-gray-600 text-2xl cursor-pointer hover:bg-gray-700 transition" onclick="openBinderEditor(${i})">+</div>`); 
    });
}
function renderAuction() {
    const db = getAuctionDB(); const g = document.getElementById('auction-grid'); g.innerHTML = '';
    db.reverse().forEach(item => {
        const isMine = item.seller === currentUser;
        g.insertAdjacentHTML('beforeend', `<div class="bg-gray-900 border border-gray-700 p-3 rounded-lg flex flex-col items-center relative shadow"><span class="absolute top-1 left-1 bg-black/70 text-xs px-1 rounded font-bold">${item.seller}</span><img src="${item.img}" class="h-32 object-contain mb-2" loading="lazy"><span class="font-bold text-yellow-400 mb-2">${item.price} 🪙</span><button onclick="${isMine?`cancelAuction('${item.id}')`:`buyAuction('${item.id}')`}" class="w-full py-1 text-sm font-bold rounded transition ${isMine?'bg-red-600 hover:bg-red-500':'bg-blue-600 hover:bg-blue-500'} text-white shadow">${isMine?'등록 취소':'구매하기'}</button></div>`);
    });
}
function openAuctionRegisterModal() { document.getElementById('auction-sel-preview').innerHTML = '<span class="text-gray-500 text-sm font-bold bg-gray-800 px-4 py-2 rounded">클릭하여 중복 카드 선택</span>'; document.getElementById('auction-price').value = ''; document.getElementById('auction-reg-modal').classList.remove('hidden'); }
function closeAuctionRegisterModal() { document.getElementById('auction-reg-modal').classList.add('hidden'); }
function submitAuction() {
    const imgEl = document.querySelector('#auction-sel-preview img'); if(!imgEl) { showToast("등록 실패", "먼저 등록할 카드를 선택하세요.", true); return; }
    const cardId = imgEl.getAttribute('data-id'); const price = parseInt(document.getElementById('auction-price').value); 
    if(!price || price < 100) { showToast("등록 실패", "올바른 가격을 입력하세요.", true); return; }
    if(gameState.inventory[cardId] <= 1) { showToast("등록 실패", "중복 카드만 등록 가능합니다.", true); return; }
    gameState.inventory[cardId]--; saveGame();
    let adb = getAuctionDB(); adb.push({ id: 'AUC_'+Date.now(), seller: currentUser, cardId: cardId, img: gameState.miniCardDB[cardId].i, r: gameState.miniCardDB[cardId].r, price: price }); saveAuctionDB(adb);
    closeAuctionRegisterModal(); renderAuction(); showToast("등록 완료", "경매장에 카드가 등록되었습니다.");
}
function buyAuction(aucId) {
    let adb = getAuctionDB(); const itemIndex = adb.findIndex(x=>x.id===aucId); if(itemIndex===-1) { showToast("구매 실패", "이미 다른 유저가 구매했습니다.", true); return; }
    const item = adb[itemIndex]; if(!isAdmin && gameState.currency < item.price) { showToast("구매 실패", "코인이 부족합니다.", true); return; }
    if(!isAdmin) gameState.currency -= item.price; updateCurrencyUI();
    gameState.inventory[item.cardId] = (gameState.inventory[item.cardId]||0)+1; 
    if(!gameState.miniCardDB[item.cardId]) gameState.miniCardDB[item.cardId] = {r:item.r, d:[], i:item.img, t:item.t||'Colorless'};
    let gdb = getGlobalDB(); if(gdb[item.seller]) { gdb[item.seller].offlineCurrency = (gdb[item.seller].offlineCurrency||0) + item.price; saveGlobalDB(gdb); }
    adb.splice(itemIndex, 1); saveAuctionDB(adb); addQuestProgress('unique', 0); checkAchievements(); saveGame(); renderAuction(); playSound('reward'); showToast("구매 성공!", "카드를 획득했습니다.");
}
function cancelAuction(aucId) { let adb = getAuctionDB(); const itemIndex = adb.findIndex(x=>x.id===aucId); if(itemIndex===-1) return; const item = adb[itemIndex]; gameState.inventory[item.cardId] = (gameState.inventory[item.cardId]||0)+1; saveGame(); adb.splice(itemIndex, 1); saveAuctionDB(adb); renderAuction(); }

function renderFriends() {
    let db = getGlobalDB(); let me = db[currentUser] || { friends:[], requests:[] }; 
    if(!me.friends) me.friends =[]; if(!me.requests) me.requests =[]; document.getElementById('req-count').innerText = me.requests.length; 
    const reqList = document.getElementById('friend-requests-list'); reqList.innerHTML = '';
    me.requests.forEach(reqId => { reqList.insertAdjacentHTML('beforeend', `<div class="flex justify-between items-center bg-gray-900 p-2 rounded border border-gray-700"><span class="font-bold text-sm">${reqId}</span><div class="flex gap-2"><button onclick="acceptFriend('${reqId}')" class="bg-green-600 hover:bg-green-500 transition text-xs px-3 py-1 rounded">수락</button><button onclick="rejectFriend('${reqId}')" class="bg-red-600 hover:bg-red-500 transition text-xs px-3 py-1 rounded">거절</button></div></div>`); });
    const flist = document.getElementById('friends-list'); flist.innerHTML = '';
    me.friends.forEach(fId => { const fav = db[fId]?.cosmetics?.avatar || 0; flist.insertAdjacentHTML('beforeend', `<div class="bg-gray-900 p-4 rounded-lg border border-gray-700 flex flex-col gap-3 shadow"><div class="flex items-center gap-2 border-b border-gray-700 pb-2"><img src="${getAvatarUrl(fav)}" class="w-8 h-8 bg-gray-800 rounded-full border border-gray-500 pixelated"><span class="font-bold text-lg">${fId}</span></div><div class="flex gap-2"><button onclick="openTradeModal('${fId}')" class="flex-1 bg-yellow-600 hover:bg-yellow-500 text-white font-bold py-2 rounded text-sm transition shadow">교환 신청하기</button></div></div>`); });
    const tdb = getTradesDB(); const myTrades = tdb.filter(t => t.to === currentUser && t.status === 'pending'); 
    const tList = document.getElementById('trade-requests-list'); tList.innerHTML = '';
    myTrades.forEach(t => {
        const myCard = gameState.miniCardDB[t.reqCardId]; const senderSave = readUserSave(t.from); const offerCard = senderSave?.miniCardDB[t.offerCardId]; if(!myCard || !offerCard) return; 
        tList.insertAdjacentHTML('beforeend', `<div class="bg-gray-900 border border-gray-700 p-4 rounded-lg flex flex-col md:flex-row justify-between items-center gap-4 shadow"><div class="flex items-center gap-4 flex-1"><div class="text-center"><img src="${offerCard.i}" class="h-20 object-contain rounded shadow" loading="lazy"><span class="text-[10px] block mt-1 text-green-400 font-bold">받을 카드</span></div><span class="text-2xl">↔️</span><div class="text-center"><img src="${myCard.i}" class="h-20 object-contain rounded shadow" loading="lazy"><span class="text-[10px] block mt-1 text-red-400 font-bold">내어줄 카드</span></div><div class="ml-4"><p class="text-sm text-gray-400">보낸 사람:</p><p class="font-bold text-blue-400 text-lg">${t.from}</p></div></div><div class="flex flex-col gap-2"><button onclick="acceptTrade('${t.id}')" class="bg-green-600 hover:bg-green-500 transition font-bold py-2 px-6 rounded shadow text-sm">교환 수락</button><button onclick="rejectTrade('${t.id}')" class="bg-red-600 hover:bg-red-500 transition font-bold py-1 px-6 rounded shadow text-sm">거절</button></div></div>`);
    });
}
function sendFriendRequest() { 
    const target = document.getElementById('add-friend-id').value.trim(); if(!target || target === currentUser) return showToast("안내", "유효한 아이디를 입력하세요.", true);
    let db = getGlobalDB(); if(!db[target]) return showToast("안내", "존재하지 않는 유저입니다.", true);
    if(!db[target].requests) db[target].requests =[]; if(db[target].requests.includes(currentUser) || (db[target].friends||[]).includes(currentUser)) return showToast("안내", "이미 요청했거나 친구입니다.", true);
    db[target].requests.push(currentUser); saveGlobalDB(db); document.getElementById('add-friend-id').value = ''; showToast("완료", "친구 요청 전송!"); renderFriends();
}
function acceptFriend(reqId) { let db = getGlobalDB(); db[currentUser].requests = db[currentUser].requests.filter(id => id !== reqId); if(!db[currentUser].friends) db[currentUser].friends =[]; if(!db[reqId].friends) db[reqId].friends =[]; db[currentUser].friends.push(reqId); db[reqId].friends.push(currentUser); saveGlobalDB(db); renderFriends(); }
function rejectFriend(reqId) { let db = getGlobalDB(); db[currentUser].requests = db[currentUser].requests.filter(id => id !== reqId); saveGlobalDB(db); renderFriends(); }

function getTradeFee(rarity) { const r = getRarityGrade(rarity); return r===3 ? 1000 : r===2 ? 500 : r===1 ? 300 : 100; }
let tradeTarget=null, selOffer=null, selReq=null, selFee=0;
function openTradeModal(fId) {
    const friendSave = readUserSave(fId); if(!friendSave) { showToast("오류", "상대방 데이터를 불러올 수 없습니다.", true); return; }
    tradeTarget = fId; selOffer = null; selReq = null; selFee = 0; document.getElementById('trade-target-name').innerText = `To. ${fId}`;
    const myGrid = document.getElementById('trade-my-cards'); myGrid.innerHTML = ''; const theirGrid = document.getElementById('trade-their-cards'); theirGrid.innerHTML = '';
    document.getElementById('btn-submit-trade').disabled = true; document.getElementById('btn-submit-trade').className = "bg-gray-600 text-gray-400 font-bold py-2 px-6 rounded-lg transition"; document.getElementById('trade-fee-display').innerText = "선택 시 표시";
    let myHasDupe = false, theirHasDupe = false;
    let myKeys = Object.keys(gameState.inventory).filter(id => gameState.inventory[id] > 1); myKeys.sort((a, b) => getCardSortValue(b) - getCardSortValue(a));
    myKeys.forEach(id => { if(gameState.miniCardDB[id]) { myHasDupe = true; myGrid.insertAdjacentHTML('beforeend', `<img src="${gameState.miniCardDB[id].i}" class="card-select w-20 rounded" onclick="selectTradeCard('offer', '${id}', this, ${getTradeFee(gameState.miniCardDB[id].r)})" loading="lazy">`); } });
    let theirKeys = Object.keys(friendSave.inventory || {}).filter(id => friendSave.inventory[id] > 1 && friendSave.miniCardDB[id]);
    theirKeys.forEach(id => { theirHasDupe = true; theirGrid.insertAdjacentHTML('beforeend', `<img src="${friendSave.miniCardDB[id].i}" class="card-select w-20 rounded" onclick="selectTradeCard('req', '${id}', this)" loading="lazy">`); });
    if(!myHasDupe) myGrid.innerHTML = '<p class="text-sm text-gray-500 w-full text-center py-10">거래 가능한 중복 카드가 없습니다.</p>'; if(!theirHasDupe) theirGrid.innerHTML = '<p class="text-sm text-gray-500 w-full text-center py-10">상대방이 가진 중복 카드가 없습니다.</p>';
    document.getElementById('trade-modal').classList.remove('hidden');
}
function selectTradeCard(type, cardId, el, fee = 0) {
    const container = document.getElementById(type === 'offer' ? 'trade-my-cards' : 'trade-their-cards');
    container.querySelectorAll('.card-select').forEach(img => img.classList.remove('selected')); el.classList.add('selected');
    if(type === 'offer') { selOffer = cardId; selFee = fee; document.getElementById('trade-fee-display').innerText = `${fee}🪙`; } else { selReq = cardId; }
    if(selOffer && selReq) { const btn = document.getElementById('btn-submit-trade'); btn.disabled = false; btn.className = "bg-blue-600 hover:bg-blue-500 text-white font-bold py-2 px-6 rounded-lg transition shadow"; }
}
function closeTradeModal() { document.getElementById('trade-modal').classList.add('hidden'); }
function submitTradeRequest() {
    if(!isAdmin && gameState.currency < selFee) { showToast("오류", "수수료가 부족합니다.", true); return; }
    let tdb = getTradesDB(); tdb.push({ id: 'TRD_'+Date.now(), from: currentUser, to: tradeTarget, offerCardId: selOffer, reqCardId: selReq, fee: selFee, status: 'pending' }); saveTradesDB(tdb); 
    closeTradeModal(); showToast("완료", "거래 신청을 보냈습니다!"); renderFriends();
}
function acceptTrade(tradeId) {
    let tdb = getTradesDB(); const trade = tdb.find(t => t.id === tradeId); if(!trade) return;
    const senderSave = readUserSave(trade.from);
    if(!senderSave || (senderSave.inventory[trade.offerCardId]||0) <= 1 || (gameState.inventory[trade.reqCardId]||0) <= 1 || senderSave.currency < trade.fee) { trade.status = 'failed'; saveTradesDB(tdb); renderFriends(); showToast("교환 취소", "조건이 맞지 않아 취소되었습니다.", true); return; }
    gameState.inventory[trade.reqCardId] -= 1; gameState.inventory[trade.offerCardId] = (gameState.inventory[trade.offerCardId]||0) + 1; gameState.miniCardDB[trade.offerCardId] = senderSave.miniCardDB[trade.offerCardId];
    senderSave.inventory[trade.offerCardId] -= 1; senderSave.inventory[trade.reqCardId] = (senderSave.inventory[trade.reqCardId]||0) + 1; senderSave.miniCardDB[trade.reqCardId] = gameState.miniCardDB[trade.reqCardId]; senderSave.currency -= trade.fee; 
    writeUserSave(trade.from, senderSave); trade.status = 'completed'; saveTradesDB(tdb);
    addExp(20); addQuestProgress('sell_trade', 1); checkAchievements(); saveGame(); updateCurrencyUI(); renderFriends(); playSound('epic'); showToast("성공", "교환이 완료되었습니다!");
}
function rejectTrade(tradeId) { let tdb = getTradesDB(); const t = tdb.find(x => x.id === tradeId); if(t) { t.status = 'rejected'; saveTradesDB(tdb); renderFriends(); } }

function renderRanking() {
    const listLevel = document.getElementById('ranking-list-level'); listLevel.innerHTML = '';
    const listCards = document.getElementById('ranking-list-cards'); listCards.innerHTML = '';
    let usersData =[]; const db = getGlobalDB();
    for (let uid in db) {
        if(uid === ADMIN_ID) continue; 
        try { let saved = localStorage.getItem(`pokemonTcgSave_${uid}`); if (saved) { let uSave = JSON.parse(decodeURIComponent(atob(saved))); usersData.push({ id: uid, level: uSave.level || 1, cards: Object.keys(uSave.miniCardDB || {}).length, title: uSave.title || '', av: uSave.cosmetics?.avatar || 0 }); } } catch(e){} 
    }
    if (usersData.length === 0) { listLevel.innerHTML = '<p class="text-center text-gray-500 py-4">데이터가 없습니다.</p>'; listCards.innerHTML = '<p class="text-center text-gray-500 py-4">데이터가 없습니다.</p>'; return; }
    let rankByLevel =[...usersData].sort((a,b) => b.level - a.level || b.cards - a.cards).slice(0, 20);
    rankByLevel.forEach((u, idx) => { const isMe = (u.id === currentUser); listLevel.insertAdjacentHTML('beforeend', `<div class="flex justify-between items-center bg-gray-900 p-3 rounded-lg border ${isMe ? 'border-yellow-500 rank-highlight shadow-[0_0_10px_rgba(234,179,8,0.3)]' : 'border-gray-700'}"><div class="flex items-center gap-3"><span class="font-bold text-lg ${idx===0?'text-yellow-400':idx===1?'text-gray-300':idx===2?'text-orange-400':'text-gray-500'} w-8 text-center">${idx+1}위</span><img src="${getAvatarUrl(u.av)}" class="w-8 h-8 bg-gray-800 rounded-full border border-gray-500 pixelated"><span class="font-bold text-white">${u.title ? '<span class="text-xs text-yellow-500 bg-yellow-900/50 px-1 rounded mr-1">['+u.title+']</span>' : ''}${u.id} ${isMe ? '(나)' : ''}</span></div><span class="font-bold text-blue-400 text-lg">Lv.${u.level}</span></div>`); });
    let rankByCards =[...usersData].sort((a,b) => b.cards - a.cards || b.level - a.level).slice(0, 20);
    rankByCards.forEach((u, idx) => { const isMe = (u.id === currentUser); listCards.insertAdjacentHTML('beforeend', `<div class="flex justify-between items-center bg-gray-900 p-3 rounded-lg border ${isMe ? 'border-yellow-500 rank-highlight shadow-[0_0_10px_rgba(234,179,8,0.3)]' : 'border-gray-700'}"><div class="flex items-center gap-3"><span class="font-bold text-lg ${idx===0?'text-yellow-400':idx===1?'text-gray-300':idx===2?'text-orange-400':'text-gray-500'} w-8 text-center">${idx+1}위</span><img src="${getAvatarUrl(u.av)}" class="w-8 h-8 bg-gray-800 rounded-full border border-gray-500 pixelated"><span class="font-bold text-white">${u.title ? '<span class="text-xs text-yellow-500 bg-yellow-900/50 px-1 rounded mr-1">['+u.title+']</span>' : ''}${u.id} ${isMe ? '(나)' : ''}</span></div><span class="font-bold text-green-400 text-lg">${u.cards} 종</span></div>`); });
}

// ==============================================
// 9. 탭 라우팅
// ==============================================
function switchTab(tab) {
    if(!currentUser && tab !== 'auth') { showToast("권한 없음", "먼저 로그인을 해주세요.", true); return; }
    clearTimeout(autoReturnTimer); 
    const views =['view-store','view-opening','view-pokedex','view-quests','view-social','view-ranking','view-battle'];
    views.forEach(v => { document.getElementById(v)?.classList.toggle('hidden', v !== `view-${tab}`); document.getElementById(v)?.classList.toggle('flex', v === `view-${tab}`); });
    const tabs =['store','pokedex','quests','social','ranking','battle'];
    tabs.forEach(t => { document.getElementById(`btn-tab-${t}`)?.classList.replace(t===tab?'bg-gray-700':'bg-blue-600', t===tab?'bg-blue-600':'bg-gray-700'); document.getElementById(`btn-tab-${t}`)?.classList.replace(t===tab?'text-gray-300':'text-white', t===tab?'text-white':'text-gray-300'); });
    
    if(tab==='store'||tab==='opening') { 
        document.getElementById('pack-opening-area').classList.remove('hidden'); document.getElementById('pack-results').classList.add('hidden'); 
        document.getElementById('btn-flip-all').classList.add('hidden'); document.getElementById('btn-skip')?.classList.add('hidden'); 
        document.getElementById('pack-container')?.classList.remove('tear-animation'); if(tab==='store') renderStoreSub('pack'); 
    }
    else if(tab==='pokedex') renderPokedex(); 
    else if(tab==='quests') renderQuestSub('quests'); 
    else if(tab==='social') renderSocialSub('binder'); 
    else if(tab==='battle') renderBattleSub('normal'); 
    else if(tab==='ranking') renderRanking();
    
    let gdb = getGlobalDB(); if(gdb[currentUser] && gdb[currentUser].offlineCurrency) { gameState.currency += gdb[currentUser].offlineCurrency; gameState.stats.coinsEarned += gdb[currentUser].offlineCurrency; checkAchievements(); delete gdb[currentUser].offlineCurrency; saveGlobalDB(gdb); saveGame(); updateCurrencyUI(); showToast("판매 완료", "오프라인 동안 경매장 카드가 판매되었습니다!"); }
}

function updateCurrencyUI() { document.getElementById('currency-display').innerText = isAdmin ? `♾️` : `${gameState.currency} 🪙`; document.getElementById('ticket-display').innerText = isAdmin ? `♾️` : `${gameState.tickets} 🎫`; }

window.onload = () => { 
    document.getElementById('app-container').classList.add('hidden');
    // [포트폴리오용] ?guest=1 로 열면 가입 없이 '게스트' 계정으로 바로 시작 (이 브라우저에만 저장)
    if (new URLSearchParams(location.search).has('guest')) {
        const db = getGlobalDB();
        if (!db['게스트']) { db['게스트'] = { pw: btoa(encodeURIComponent('guest')), friends: [], binder: Array(9).fill(null), title: '' }; saveGlobalDB(db); }
        return startSession('게스트');
    }
    const lastUser = localStorage.getItem('pokemonTcgLastUser'); 
    if (lastUser && getGlobalDB()[lastUser]) startSession(lastUser); else { document.getElementById('auth-screen').classList.remove('hidden'); switchAuthTab('login'); }
};