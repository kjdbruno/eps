<template>
    <q-layout view="hHh lpr fFf">
        <SiteHeader />
        <q-page-container>
            <!-- the home and the list pages are full width, with their own banner and sections; every other signed-in
                 page gets the same centered "wide" body the guest pages use. -->
            <q-page v-if="FULL_WIDTH.includes(route.path)">
                <router-view />
            </q-page>
            <q-page v-else class="pt-page">
                <router-view />
            </q-page>
        </q-page-container>
        <SiteFooter />
    </q-layout>
</template>

<script setup>
import { useRoute } from 'vue-router';
import SiteHeader from 'src/components/SiteHeader.vue';
import SiteFooter from 'src/components/SiteFooter.vue';

const route = useRoute();
const FULL_WIDTH = ['/home', '/home/complaint', '/home/discussion', '/home/poll'];
</script>
