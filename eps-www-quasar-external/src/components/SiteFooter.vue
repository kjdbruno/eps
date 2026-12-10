<template>
    <footer class="pt-footer">
        <div class="pt-footer-in">
            <div>
                <div class="pt-footer-h">{{ $t('footer.title') }}</div>
                <div class="pt-footer-t">{{ $t('footer.text') }}</div>
            </div>
            <div>
                <div class="pt-footer-h">{{ $t('footer.quickLinks') }}</div>
                <router-link to="/file-complaint">{{ $t('nav.fileFeedback') }}</router-link>
                <router-link to="/discussion">{{ $t('nav.discussion') }}</router-link>
                <router-link to="/poll">{{ $t('nav.survey') }}</router-link>
            </div>
            <div>
                <div class="pt-footer-h">{{ $t('footer.contact') }}</div>
                <div class="pt-footer-c"><q-icon name="bi-geo-alt" />{{ $t('footer.cityHall') }}</div>
                <div class="pt-footer-c"><q-icon name="bi-envelope" />cicto@sanfernandocity.gov.ph</div>
            </div>
        </div>
        <div class="pt-footer-bar">&copy; {{ year }} {{ $t('footer.rights') }}</div>
    </footer>
</template>

<script setup>
const year = new Date().getFullYear();
</script>
