import { ref, computed, onMounted } from 'vue';
import { t } from 'src/i18n';

// `label` is a key under "weather" in the message files, so the words follow the chosen language
const weatherCodes = {
    0: { label: 'clear', icon: 'bi-sun' },
    1: { label: 'mainlyClear', icon: 'bi-brightness-high' },
    2: { label: 'partlyCloudy', icon: 'bi-cloud-sun' },
    3: { label: 'overcast', icon: 'bi-clouds' },
    45: { label: 'foggy', icon: 'bi-cloud-fog2' },
    48: { label: 'foggy', icon: 'bi-cloud-fog2' },
    51: { label: 'lightDrizzle', icon: 'bi-cloud-drizzle' },
    53: { label: 'drizzle', icon: 'bi-cloud-drizzle' },
    55: { label: 'denseDrizzle', icon: 'bi-cloud-drizzle' },
    61: { label: 'lightRain', icon: 'bi-cloud-rain' },
    63: { label: 'rain', icon: 'bi-cloud-rain-heavy' },
    65: { label: 'heavyRain', icon: 'bi-cloud-rain-heavy' },
    71: { label: 'lightSnow', icon: 'bi-cloud-snow' },
    73: { label: 'snow', icon: 'bi-cloud-snow' },
    75: { label: 'heavySnow', icon: 'bi-cloud-snow' },
    80: { label: 'showers', icon: 'bi-cloud-rain' },
    81: { label: 'showers', icon: 'bi-cloud-rain-heavy' },
    82: { label: 'violentShowers', icon: 'bi-cloud-rain-heavy' },
    95: { label: 'thunderstorm', icon: 'bi-cloud-lightning' },
    96: { label: 'thunderHail', icon: 'bi-cloud-lightning-rain' },
    99: { label: 'thunderHail', icon: 'bi-cloud-lightning-rain' },
};

// Geolocation + Open-Meteo current weather, shared by IndexPage (guest) and HomePage
// (authenticated) so both show the identical weather card. Auto-loads on mount.
export function useWeather() {
    const geoStatus = ref('idle'); // idle | loading | ready | error
    const geoErrorKey = ref(''); // the message is looked up when shown, so it follows the language
    const geoError = computed(() => (geoErrorKey.value ? t(geoErrorKey.value) : ''));
    const weather = ref(null);
    const locationName = ref('');

    const weatherInfo = computed(() => {
        const w = weatherCodes[weather.value?.weathercode] || { label: 'unknown', icon: 'bi-cloud' };
        return { icon: w.icon, label: t('weather.' + w.label) }; // t() reads the language, so this follows the switch
    });

    const loadWeather = () => {
        if (!navigator.geolocation) {
            geoStatus.value = 'error';
            geoErrorKey.value = 'weather.noGeo';
            return;
        }
        geoStatus.value = 'loading';
        geoErrorKey.value = '';
        navigator.geolocation.getCurrentPosition(
            async (position) => {
                const { latitude, longitude } = position.coords;
                try {
                    const [weatherRes, geoRes] = await Promise.all([
                        fetch(`https://api.open-meteo.com/v1/forecast?latitude=${latitude}&longitude=${longitude}&current_weather=true&timezone=auto`),
                        fetch(`https://nominatim.openstreetmap.org/reverse?format=json&lat=${latitude}&lon=${longitude}&zoom=10`),
                    ]);
                    const weatherData = await weatherRes.json();
                    weather.value = weatherData.current_weather;

                    if (geoRes.ok) {
                        const geoData = await geoRes.json();
                        const addr = geoData.address || {};
                        locationName.value = [
                            addr.city || addr.town || addr.municipality || addr.village,
                            addr.state,
                        ].filter(Boolean).join(', ') || geoData.display_name || '';
                    }
                    geoStatus.value = 'ready';
                } catch (e) {
                    console.error(e);
                    geoStatus.value = 'error';
                    geoErrorKey.value = 'weather.loadFail';
                }
            },
            (err) => {
                geoStatus.value = 'error';
                geoErrorKey.value = err.code === err.PERMISSION_DENIED ? 'weather.denied' : 'weather.noLocation';
            },
            { timeout: 10000 }
        );
    };

    onMounted(loadWeather);

    return { geoStatus, geoError, weather, locationName, weatherInfo, loadWeather };
}
