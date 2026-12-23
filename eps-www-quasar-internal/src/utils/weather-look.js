// How the weather of GET /api/weather is drawn and worded (the same words and signal colours as the phone app).

// WMO weather codes -> [label, icon by day, icon by night]
const LOOKS = {
    0: ['Clear', 'bi-sun', 'bi-moon-stars'],
    1: ['Mostly clear', 'bi-brightness-high', 'bi-moon-stars'],
    2: ['Partly cloudy', 'bi-cloud-sun', 'bi-cloud-moon'],
    3: ['Overcast', 'bi-clouds'],
    45: ['Fog', 'bi-cloud-fog2'],
    48: ['Fog', 'bi-cloud-fog2'],
    51: ['Drizzle', 'bi-cloud-drizzle'],
    53: ['Drizzle', 'bi-cloud-drizzle'],
    55: ['Drizzle', 'bi-cloud-drizzle'],
    56: ['Drizzle', 'bi-cloud-drizzle'],
    57: ['Drizzle', 'bi-cloud-drizzle'],
    61: ['Light rain', 'bi-cloud-rain'],
    63: ['Rain', 'bi-cloud-rain'],
    65: ['Heavy rain', 'bi-cloud-rain-heavy'],
    66: ['Light rain', 'bi-cloud-rain'],
    67: ['Rain', 'bi-cloud-rain'],
    80: ['Light showers', 'bi-cloud-drizzle'],
    81: ['Showers', 'bi-cloud-rain'],
    82: ['Heavy showers', 'bi-cloud-rain-heavy'],
    95: ['Thunderstorm', 'bi-cloud-lightning-rain'],
    96: ['Thunderstorm with hail', 'bi-cloud-lightning-rain'],
    99: ['Thunderstorm with hail', 'bi-cloud-lightning-rain'],
};

export const weatherLook = (code, isDay = true) => {
    const [label, day, night] = LOOKS[code] || ['Cloudy', 'bi-cloud'];
    return { label, icon: isDay ? day : (night || day) };
};

const COMPASS = ['north', 'north-east', 'east', 'south-east', 'south', 'south-west', 'west', 'north-west'];
export const compass = (degrees) => COMPASS[Math.round((((degrees % 360) + 360) % 360) / 45) % 8];

export const uvWord = (uv) => {
    if (uv < 3) return 'Low';
    if (uv < 6) return 'Moderate';
    if (uv < 8) return 'High';
    if (uv < 11) return 'Very high';
    return 'Extreme';
};

export const airColor = (aqi) => {
    if (aqi === null || aqi === undefined) return '#8493AC';
    if (aqi <= 50) return '#2E9F5B';
    if (aqi <= 100) return '#E6B800';
    if (aqi <= 150) return '#F08A00';
    if (aqi <= 200) return '#D7263D';
    if (aqi <= 300) return '#8E24AA';
    return '#7E0023';
};

// PAGASA's Tropical Cyclone Wind Signals
export const SIGNALS = [
    { level: 1, range: '39–61 km/h', words: 'Strong winds', color: '#1E9BE0', ink: '#FFFFFF' },
    { level: 2, range: '62–88 km/h', words: 'Gale-force winds', color: '#E6B800', ink: '#3A2E00' },
    { level: 3, range: '89–117 km/h', words: 'Storm-force winds', color: '#F08A00', ink: '#FFFFFF' },
    { level: 4, range: '118–184 km/h', words: 'Typhoon-force winds', color: '#D7263D', ink: '#FFFFFF' },
    { level: 5, range: '185 km/h or more', words: 'Catastrophic winds', color: '#8E24AA', ink: '#FFFFFF' },
];
export const signalLook = (level) => SIGNALS.find((s) => s.level === level) || { level: 0, color: '#2E9F5B', ink: '#FFFFFF' };
