<template>
    <div class="hm-wx">
        <template v-if="geoStatus === 'loading'">
            <q-spinner-ios size="1.4em" color="white" />
            <small>{{ t('landing.gettingLocation') }}</small>
        </template>
        <template v-else-if="geoStatus === 'ready' && weather">
            <q-icon :name="weatherInfo.icon" />
            <b>{{ Math.round(weather.temperature) }}&deg;C</b>
            <div>
                <span>{{ weatherInfo.label }} · {{ locationName || t('landing.yourLocation') }}</span>
                <small>{{ t('landing.windLine', { speed: Math.round(weather.windspeed), ago: ago(weather.time) }) }}</small>
            </div>
        </template>
        <template v-else>
            <q-icon name="bi-geo-alt" />
            <small>{{ geoError || t('landing.enableLocation') }}</small>
            <q-btn flat rounded no-caps class="pt-more" icon-right="bi-arrow-clockwise" color="primary" :label="t('landing.tryAgain')" @click="loadWeather" />
        </template>
    </div>
</template>

<script setup>
import moment from 'moment';
import { useI18n } from 'vue-i18n';
import { useWeather } from 'src/composables/useWeather';

const { t, locale } = useI18n();
const { geoStatus, geoError, weather, locationName, weatherInfo, loadWeather } = useWeather();
// reading locale makes the screen redraw the time when the language is switched
const ago = (time) => { void locale.value; return moment(time).fromNow(); };
</script>
