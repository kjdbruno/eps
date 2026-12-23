<template>
    <!-- the shape of the cards while they are on the way -->
    <div class="bc-grid bc-grid--one" aria-busy="true">
        <div v-for="n in 3" :key="n" class="lp-skel">
            <q-skeleton class="lp-skel-tile" square />
            <div class="lp-skel-body">
                <q-skeleton type="text" width="30%" />
                <q-skeleton type="text" width="85%" height="26px" />
                <q-skeleton type="text" width="60%" />
                <q-skeleton type="QBtn" width="120px" class="self-end" />
            </div>
        </div>
    </div>
</template>
