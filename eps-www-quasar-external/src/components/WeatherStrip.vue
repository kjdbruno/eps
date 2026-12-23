<template>
    <div class="hm-weather">
        <template v-if="geoStatus === 'loading'">
            <q-spinner-ios size="1.6em" color="white" />
            <small>{{ t('landing.gettingLocation') }}</small>
        </template>
        <template v-else-if="geoStatus === 'ready' && weather">
            <q-icon :name="weatherInfo.icon" />
            <div>
                <b>{{ Math.round(weather.temperature) }}&deg;C</b>
                <small class="text-uppercase">{{ weatherInfo.label }}</small>
            </div>
            <div class="hm-weather-where">
                <div><q-icon name="bi-geo-alt-fill" /> {{ locationName || t('landing.yourLocation') }}</div>
                <div>{{ t('landing.windLine', { speed: Math.round(weather.windspeed), ago: ago(weather.time) }) }}</div>
            </div>
        </template>
        <template v-else>
            <q-icon name="bi-geo-alt" />
            <small class="col">{{ geoError || t('landing.enableLocation') }}</small>
            <q-btn rounded flat dense no-caps color="secondary" :label="t('landing.tryAgain')" @click="loadWeather" />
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
