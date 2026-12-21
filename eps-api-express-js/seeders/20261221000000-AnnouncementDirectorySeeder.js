'use strict';
// Sample announcements (each says it is a sample, with a drawn picture made here) and the first entries of the directory.
// Running it again adds only what is missing. Nobody is notified about the samples.
const fs = require('fs');
const path = require('path');
const sharp = require('sharp');

const FOLDER = path.join(__dirname, '../public/uploads/announcements');

// ---- small drawn scenes, so the samples need no photographs of real places or people ----
const sky = (top, bottom) => `<defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${top}"/><stop offset="1" stop-color="${bottom}"/></linearGradient></defs><rect width="1200" height="800" fill="url(#s)"/>`;
const sun = (x, y, r, c = '#FFE29A') => `<circle cx="${x}" cy="${y}" r="${r * 1.7}" fill="${c}" opacity=".25"/><circle cx="${x}" cy="${y}" r="${r}" fill="${c}"/>`;
const hills = (a, b) => `<path d="M0 560 C200 420 360 470 520 540 C700 380 940 400 1200 520 V800 H0Z" fill="${a}"/><path d="M0 660 C260 560 480 640 700 660 C900 560 1060 580 1200 640 V800 H0Z" fill="${b}"/>`;
const palm = (x, y, s = 1) => `<g transform="translate(${x} ${y}) scale(${s})"><path d="M0 0 C10 -90 4 -160 26 -230 L44 -226 C26 -150 30 -80 26 0Z" fill="#6B4A32"/><g fill="#1F7A4D"><path d="M34 -232 C-10 -300 -90 -290 -120 -240 C-70 -262 -20 -250 34 -224Z"/><path d="M34 -232 C80 -300 160 -290 188 -236 C140 -262 90 -250 34 -224Z"/><path d="M34 -232 C10 -320 40 -350 96 -352 C60 -320 48 -290 44 -228Z"/><path d="M34 -232 C-30 -240 -70 -200 -78 -150 C-44 -196 -6 -216 40 -222Z"/></g></g>`;
const person = (x, y, c) => `<g transform="translate(${x} ${y})"><circle cx="0" cy="-86" r="20" fill="#F1C7A0"/><path d="M-30 0 C-30 -48 -18 -64 0 -64 C18 -64 30 -48 30 0Z" fill="${c}"/></g>`;
const house = (x, y, w, h, wall, roof) => `<rect x="${x}" y="${y - h}" width="${w}" height="${h}" fill="${wall}"/><path d="M${x - 18} ${y - h} L${x + w / 2} ${y - h - 70} L${x + w + 18} ${y - h}Z" fill="${roof}"/><rect x="${x + w / 2 - 22}" y="${y - 70}" width="44" height="70" fill="#5B6B8C"/><rect x="${x + 20}" y="${y - h + 26}" width="40" height="36" fill="#CFE6FF"/><rect x="${x + w - 60}" y="${y - h + 26}" width="40" height="36" fill="#CFE6FF"/>`;

const SCENES = {
    sunrise: `${sky('#3F6FB5', '#F7B36B')}${sun(820, 360, 90)}<rect y="470" width="1200" height="330" fill="#2E7DA6"/><path d="M0 520 q60 -18 120 0 t120 0 t120 0 t120 0 t120 0 t120 0 t120 0 t120 0 t120 0 t120 0" stroke="#A8DAE8" stroke-width="8" fill="none"/><path d="M0 640 C300 580 520 700 1200 620 V800 H0Z" fill="#F4D9A6"/>${palm(150, 690, 1.3)}${palm(300, 710, 0.9)}`,
    health: `${sky('#BFE3FF', '#EAF6FF')}${sun(1000, 150, 60)}${hills('#8FCB8A', '#5FAE66')}<path d="M300 660 V420 L600 260 L900 420 V660Z" fill="#FFFFFF"/><path d="M270 430 L600 250 L930 430" stroke="#D9483B" stroke-width="30" fill="none" stroke-linecap="round"/><rect x="565" y="350" width="70" height="170" rx="10" fill="#D9483B"/><rect x="515" y="400" width="170" height="70" rx="10" fill="#D9483B"/>${person(380, 700, '#204888')}${person(470, 720, '#E9A23B')}${person(790, 710, '#2E8B6B')}`,
    trees: `${sky('#9AD3F5', '#E8F7E4')}${sun(180, 170, 70)}${hills('#7BC07A', '#4E9B57')}<g fill="#2F7D43"><circle cx="330" cy="470" r="90"/><circle cx="880" cy="440" r="110"/><circle cx="1040" cy="520" r="70"/></g><g fill="#6B4A32"><rect x="318" y="520" width="24" height="110"/><rect x="866" y="500" width="28" height="130"/><rect x="1031" y="560" width="18" height="70"/></g>${person(520, 720, '#D9483B')}${person(650, 730, '#204888')}<path d="M590 720 C590 660 560 640 540 640 C545 690 570 705 590 706 C595 660 625 645 645 648 C640 690 615 710 590 720Z" fill="#2F9E52"/>`,
    storm: `${sky('#33415C', '#7C8BA8')}<g fill="#C5CDDC"><ellipse cx="380" cy="230" rx="210" ry="90"/><ellipse cx="540" cy="180" rx="150" ry="100"/><ellipse cx="820" cy="260" rx="230" ry="95"/></g><path d="M600 290 L520 450 L580 450 L540 590 L700 390 L620 390 L680 290Z" fill="#FFD54A"/><g stroke="#A9C8F0" stroke-width="9" stroke-linecap="round"><path d="M180 380 l-40 110 M300 420 l-40 110 M430 350 l-40 110 M780 410 l-40 110 M920 370 l-40 110 M1040 440 l-40 110"/></g>${hills('#3E6B5A', '#2B4F45')}`,
    market: `${sky('#FFE1B8', '#FFF4E3')}${sun(980, 160, 62, '#FFC857')}<rect y="620" width="1200" height="180" fill="#C9B79C"/><rect x="170" y="330" width="860" height="300" fill="#FFF8EC"/><g>${[0, 1, 2, 3, 4, 5, 6, 7].map((i) => `<path d="M${150 + i * 112} 250 h112 v90 a56 40 0 0 1 -112 0Z" fill="${i % 2 ? '#FFFFFF' : '#D9483B'}"/>`).join('')}</g><g fill="#E9A23B"><circle cx="280" cy="520" r="34"/><circle cx="346" cy="520" r="34"/><circle cx="313" cy="470" r="34"/></g><g fill="#2F9E52"><circle cx="560" cy="520" r="34"/><circle cx="626" cy="520" r="34"/><circle cx="593" cy="470" r="34"/></g><g fill="#B8483B"><circle cx="840" cy="520" r="34"/><circle cx="906" cy="520" r="34"/><circle cx="873" cy="470" r="34"/></g><rect x="200" y="555" width="800" height="80" fill="#8A6A4A"/>${person(470, 730, '#204888')}${person(750, 740, '#7A4FB0')}`,
    road: `${sky('#A9DCF7', '#EEF8FF')}${sun(220, 150, 58)}${hills('#98CD8E', '#6FB56A')}<path d="M470 800 L570 480 H640 L780 800Z" fill="#5A6275"/><path d="M620 800 L604 700 M598 650 L592 600 M588 560 L585 530" stroke="#FFD54A" stroke-width="12"/><g><path d="M330 720 l50 -130 l50 130Z" fill="#F28C28"/><rect x="352" y="640" width="56" height="18" fill="#fff"/><path d="M820 740 l56 -146 l56 146Z" fill="#F28C28"/><rect x="845" y="652" width="62" height="20" fill="#fff"/></g><rect x="760" y="470" width="230" height="90" rx="10" fill="#FFC83D"/><path d="M775 560 l60 -90 M835 560 l60 -90 M895 560 l60 -90" stroke="#2B3140" stroke-width="24"/><rect x="795" y="560" width="14" height="60" fill="#2B3140"/><rect x="940" y="560" width="14" height="60" fill="#2B3140"/>`,
    study: `${sky('#D9E4FF', '#F6F8FF')}<rect y="600" width="1200" height="200" fill="#C8A27A"/><g><rect x="280" y="480" width="360" height="56" rx="10" fill="#204888"/><rect x="310" y="536" width="330" height="56" rx="10" fill="#D9483B"/><rect x="270" y="592" width="380" height="56" rx="10" fill="#2F9E52"/></g><path d="M700 330 L900 250 L1100 330 L900 410Z" fill="#1E2A44"/><path d="M790 375 v80 c60 50 160 50 220 0 v-80 l-110 45Z" fill="#2B3A5C"/><path d="M1080 340 v120" stroke="#E9A23B" stroke-width="12"/><circle cx="1080" cy="475" r="22" fill="#E9A23B"/>`,
    hall: `${sky('#8EC5F4', '#EAF4FF')}${sun(1030, 140, 60)}<rect y="640" width="1200" height="160" fill="#8FC48A"/><rect x="250" y="370" width="700" height="270" fill="#F7F1E3"/><path d="M360 370 L600 220 L840 370Z" fill="#E7DCC2"/><circle cx="600" cy="320" r="30" fill="#204888"/><g fill="#FFFFFF">${[0, 1, 2, 3, 4, 5].map((i) => `<rect x="${300 + i * 115}" y="390" width="34" height="250"/>`).join('')}</g><rect x="560" y="520" width="80" height="120" fill="#6B4A32"/><path d="M600 220 V110" stroke="#5B6B8C" stroke-width="8"/><path d="M604 112 h96 l-24 26 l24 26 h-96Z" fill="#D9483B"/>${house(60, 660, 140, 130, '#FFE7C2', '#B8483B')}${palm(1080, 690, 1.1)}`,
};

const ANNOUNCEMENTS = [
    ['sunrise', 'program', 'Coastal Clean-up Morning', 'City Baywalk', 12, 'Join neighbours for a morning clean-up along the shore. Gloves and sacks are provided at the registration table from 6:00 AM. Bring your own water bottle and a hat.'],
    ['health', 'event', 'Free Medical and Dental Mission', 'City Plaza', 9, 'Consultations, blood pressure and sugar checks, and basic dental care, first come, first served. Please bring a valid ID and any maintenance medicine you are taking.'],
    ['storm', 'advisory', 'Rainy Weather Reminder', 'All barangays', null, 'Heavy rain is possible in the coming days. Secure loose items, keep phones charged, and avoid crossing flooded roads. Call the emergency hotlines in this app if you need help.'],
    ['market', 'news', 'Weekend Fresh Market Opens', 'Public Market Grounds', 6, 'Local farmers and fishers sell directly every Saturday and Sunday morning. Bring your own bags and help cut down on plastic.'],
    ['road', 'advisory', 'Road Repair: Expect Slow Traffic', 'Quezon Avenue', 3, 'One lane will be closed while the road surface is repaired. Allow extra travel time and follow the traffic aides on site.'],
    ['trees', 'program', 'Tree Planting Saturday', 'Barangay watershed', 16, 'Help plant native seedlings and learn how to care for them. Wear closed shoes and light long sleeves. Meet at the barangay hall.'],
    ['study', 'program', 'Scholarship Applications Now Open', 'City Hall', 20, 'Senior high school graduates and college students may apply. Prepare your school records, a certificate of residency and a recent photo.'],
    ['hall', 'news', 'City Hall Holiday Schedule', 'City Hall', null, 'Some frontline offices will have adjusted hours during the holidays. Check before you visit; feedback can still be filed in the app at any time.'],
];

const NOTE = '\n\nThis is a sample announcement for testing, not a real notice.';

// Only numbers printed on a government page are shown to citizens. The others are kept hidden until somebody at the City
// has called them: a wrong emergency number is worse than none.
const DIRECTORY = [
    // name, category, numbers, description, shown, order
    ['National Emergency Hotline', 'emergency', '911', 'Police, fire and medical emergencies, anywhere in the country.', true, 1],
    ['La Union PDRRMO', 'disaster', '0998-961-1519', 'Provincial disaster risk reduction and management office.', true, 2],
    ['Philippine Red Cross', 'medical', '143', 'Ambulance, blood and first aid.', true, 3],
    ['Citizens’ Complaint Center', 'office', '8888', 'National hotline for complaints about government service.', true, 20],
    ['City Disaster Risk Reduction (CDRRMO)', 'disaster', '0928-522-0622 / (072) 619-2437', 'Rescue and disaster response in the city.', false, 4],
    ['City Police Station', 'police', '0915-558-8888 / 0939-813-6888', 'San Fernando City police.', false, 5],
    ['City Fire Station', 'fire', '0917-183-8711', 'Fire and rescue in the city.', false, 6],
    ['San Fernando City Hall', 'office', '(072) 687-8100', 'City Hall trunk line.', false, 10],
];

const day = (daysAhead) => {
    if (daysAhead === null) return null;
    const d = new Date(Date.now() + daysAhead * 86400000);
    return d.toISOString().slice(0, 10);
};

/** @type {import('sequelize-cli').Migration} */
module.exports = {
    async up(queryInterface) {
        const has = async (table, column, value) => {
            const [rows] = await queryInterface.sequelize.query(`SELECT id FROM ${table} WHERE ${column} = ? LIMIT 1`, { replacements: [value] });
            return rows.length > 0;
        };
        fs.mkdirSync(FOLDER, { recursive: true });

        let added = 0;
        for (let i = 0; i < ANNOUNCEMENTS.length; i++) {
            const [scene, category, title, place, ahead, text] = ANNOUNCEMENTS[i];
            if (await has('announcements', 'title', title)) continue;
            const file = `sample-${scene}.jpg`;
            await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="800" viewBox="0 0 1200 800">${SCENES[scene]}</svg>`))
                .jpeg({ quality: 86 })
                .toFile(path.join(FOLDER, file));
            // newest first in the lists: a few hours apart, the first of the list being the newest
            const when = new Date(Date.now() - i * 7 * 3600000);
            await queryInterface.bulkInsert('announcements', [{
                title, body: text + NOTE, category, place, eventDate: day(ahead), image: `/uploads/announcements/${file}`,
                isActive: true, notifiedAt: when, createdBy: null, createdAt: when, updatedAt: when,
            }]);
            added++;
        }

        let numbers = 0;
        for (const [name, category, phones, description, shown, order] of DIRECTORY) {
            if (await has('directoryentries', 'name', name)) continue;
            const now = new Date();
            await queryInterface.bulkInsert('directoryentries', [{
                name, category, numbers: phones, description, address: null, sortOrder: order, isActive: shown, createdAt: now, updatedAt: now,
            }]);
            numbers++;
        }
        console.log(`Added ${added} sample announcements and ${numbers} directory entries.`);
    },

    async down(queryInterface) {
        await queryInterface.bulkDelete('announcements', { title: ANNOUNCEMENTS.map((a) => a[2]) });
        await queryInterface.bulkDelete('directoryentries', { name: DIRECTORY.map((d) => d[0]) });
    },
};
