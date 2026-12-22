<template>
    <div>
        <div class="dp-shell">
            <div class="dp-main">
                <div class="row items-center justify-between q-mb-md dp-header">
                    <div>
                        <div class="dp-eyebrow">public discussion &middot; operations overview<template v-if="scopeLabel"> &middot; {{ scopeLabel }}</template></div>
                        <div class="text-h5">{{ analyticsRangeLabel || ' ' }}</div>
                    </div>
                    <div class="row items-center q-gutter-sm">
                        <div class="dp-year-group">
                            <q-btn flat dense round size="sm" icon="bi-chevron-left" @click="stepYear(-1)">
                                <q-tooltip>Previous year</q-tooltip>
                            </q-btn>
                            <div class="dp-year-value">{{ analyticsYear }}</div>
                            <q-btn flat dense round size="sm" icon="bi-chevron-right" :disable="analyticsYear >= currentYear" @click="stepYear(1)">
                                <q-tooltip>Next year</q-tooltip>
                            </q-btn>
                        </div>
                        <div class="dp-period-group">
                            <q-btn no-caps unelevated size="sm" label="Week" class="dp-period-btn" :class="analyticsPeriod === 'week' ? 'dp-period-btn--active' : ''" @click="setAnalyticsPeriod('week')" />
                            <q-btn no-caps unelevated size="sm" label="Month" class="dp-period-btn" :class="analyticsPeriod === 'month' ? 'dp-period-btn--active' : ''" @click="setAnalyticsPeriod('month')" />
                            <q-btn no-caps unelevated size="sm" label="Year" class="dp-period-btn" :class="analyticsPeriod === 'year' ? 'dp-period-btn--active' : ''" @click="setAnalyticsPeriod('year')" />
                        </div>
                        <q-btn flat dense round size="sm" icon="bi-arrow-clockwise" :loading="loading" @click="loadDiscussions">
                            <q-tooltip>Refresh</q-tooltip>
                        </q-btn>
                    </div>
                </div>

                <!-- Needs attention: what has to be looked at. Every tile opens the matching filter of the list on the right. -->
                <div class="ov-title">needs attention</div>
                <div class="ov-attn-grid q-mb-lg">
                    <div v-if="canViewAll" class="ov-attn ov-attn--click" :class="[attnTone(unassignedCount), { 'ov-attn--on': attnFilter === 'unassigned' }]" @click="toggleAttn('unassigned')">
                        <q-icon name="bi-signpost-split" size="18px" class="ov-attn-ico" />
                        <div class="ov-attn-value">{{ unassignedCount }}</div>
                        <div class="ov-attn-label">needs an office</div>
                        <div class="ov-attn-sub">not routed yet</div>
                    </div>
                    <div class="ov-attn ov-attn--click" :class="[attnTone(expiringSoonCount, 'warn'), { 'ov-attn--on': attnFilter === 'expiring' }]" @click="toggleAttn('expiring')">
                        <q-icon name="bi-clock-history" size="18px" class="ov-attn-ico" />
                        <div class="ov-attn-value">{{ expiringSoonCount }}</div>
                        <div class="ov-attn-label">ending in 7 days</div>
                        <div class="ov-attn-sub">will close by itself</div>
                    </div>
                    <div class="ov-attn ov-attn--click" :class="[attnTone(expiredCount), { 'ov-attn--on': attnFilter === 'expired' }]" @click="toggleAttn('expired')">
                        <q-icon name="bi-hourglass-bottom" size="18px" class="ov-attn-ico" />
                        <div class="ov-attn-value">{{ expiredCount }}</div>
                        <div class="ov-attn-label">past the end date</div>
                        <div class="ov-attn-sub">closed to new comments</div>
                    </div>
                    <div class="ov-attn ov-attn--click" :class="[attnTone(quietCount, 'info'), { 'ov-attn--on': attnFilter === 'quiet' }]" @click="toggleAttn('quiet')">
                        <q-icon name="bi-megaphone" size="18px" class="ov-attn-ico" />
                        <div class="ov-attn-value">{{ quietCount }}</div>
                        <div class="ov-attn-label">no comments yet</div>
                        <div class="ov-attn-sub">open, nobody has spoken</div>
                    </div>
                </div>

                <!-- How it is going over the period -->
                <div class="ov-title">how it is going</div>
                <div class="ov-kpi-grid q-mb-lg">
                    <div class="ov-kpi">
                        <div class="ov-kpi-head"><q-icon name="bi-collection" size="16px" /> discussions</div>
                        <div class="ov-kpi-value">{{ discussions.length }}</div>
                        <div class="ov-kpi-sub">in {{ analyticsRangeLabel || 'the period' }}</div>
                    </div>
                    <div class="ov-kpi">
                        <div class="ov-kpi-head"><q-icon name="bi-broadcast" size="16px" /> open now</div>
                        <div class="ov-kpi-value">{{ openCount }}</div>
                        <div class="ov-kpi-sub">{{ share(openCount) }}% of all</div>
                    </div>
                    <div class="ov-kpi">
                        <div class="ov-kpi-head"><q-icon name="bi-chat-dots" size="16px" /> comments</div>
                        <div class="ov-kpi-value">{{ totalResp }}</div>
                        <div class="ov-kpi-sub">{{ avgResp }} per topic</div>
                    </div>
                    <div class="ov-kpi">
                        <div class="ov-kpi-head"><q-icon name="bi-stopwatch" size="16px" /> time to first comment</div>
                        <div class="ov-kpi-value">{{ formatLag(stats.avgTimeToFirstCommentMinutes) }}</div>
                        <div class="ov-kpi-sub">after it opens</div>
                    </div>
                    <div class="ov-kpi">
                        <div class="ov-kpi-head"><q-icon name="bi-arrow-repeat" size="16px" /> reopen rate</div>
                        <div class="ov-kpi-value">{{ stats.reopenRate != null ? stats.reopenRate + '%' : '—' }}</div>
                        <div class="ov-kpi-sub">closed, then opened again</div>
                    </div>
                </div>

                <!-- What is happening -->
                <div class="ov-title">what is happening</div>
                <div class="ov-duo q-mb-md">
                    <div class="ov-card">
                        <div class="ov-card-head">
                            <div class="ov-card-title">where they stand</div>
                            <div class="ov-card-note">of {{ discussions.length }}</div>
                        </div>
                        <div v-for="r in standRows" :key="r.label" class="ov-step">
                            <div class="ov-step-top">
                                <span class="ov-dot" :style="{ background: r.color }"></span>
                                <span class="ov-step-label">{{ r.label }} <i class="ov-hint">{{ r.sub }}</i></span>
                                <span class="ov-step-count">{{ r.count }}</span>
                                <span class="ov-step-pct">{{ r.pct }}%</span>
                            </div>
                            <div class="cp-meter"><div class="cp-meter-fill" :style="{ width: r.pct + '%', background: r.color }"></div></div>
                        </div>
                        <div class="ov-card-foot">Open ones take comments until a supervisor closes them or the end date passes.</div>
                    </div>

                    <div class="ov-card">
                        <div class="ov-card-head">
                            <div class="ov-card-title">who is commenting</div>
                            <div class="ov-card-note">by who they are</div>
                        </div>
                        <apexchart v-if="authorMixChartSeries.some(n => n > 0)" type="donut" height="210" :options="authorMixChartOptions" :series="authorMixChartSeries" />
                        <div v-else class="ov-empty">nobody has joined in yet</div>
                    </div>
                </div>

                <div class="ov-duo q-mb-lg">
                    <div class="ov-card">
                        <div class="ov-card-head">
                            <div class="ov-card-title">most discussed</div>
                            <div class="ov-card-note">tap one to open it</div>
                        </div>
                        <div v-for="(r, i) in topRows" :key="r.id" class="ov-step ov-rank" @click="openDetail(r)">
                            <div class="ov-step-top">
                                <span class="ov-step-n">{{ i + 1 }}</span>
                                <span class="ov-step-label">{{ r.label }}</span>
                                <span class="ov-step-count">{{ r.count }}</span>
                            </div>
                            <div class="cp-meter"><div class="cp-meter-fill" :style="{ width: r.pct + '%', background: '#204888' }"></div></div>
                        </div>
                        <div v-if="!topRows.length" class="ov-empty">no comments yet</div>
                    </div>

                    <div v-if="canViewAll" class="ov-card">
                        <div class="ov-card-head">
                            <div class="ov-card-title">discussions by office</div>
                            <div class="ov-card-note">top {{ officeRows.length }}</div>
                        </div>
                        <div v-for="r in officeRows" :key="r.label" class="ov-step">
                            <div class="ov-step-top">
                                <span class="ov-step-label"><span class="rc-code rc-code--solid">{{ r.label }}</span></span>
                                <span class="ov-step-count">{{ r.count }}</span>
                            </div>
                            <div class="cp-meter"><div class="cp-meter-fill" :style="{ width: r.pct + '%', background: '#68AFF1' }"></div></div>
                        </div>
                        <div v-if="!officeRows.length" class="ov-empty">not routed to any office yet</div>
                    </div>
                </div>

                <div class="ov-title">trends</div>
                <div class="dp-panel-grid">
                    <q-card flat class="dp-panel custom-border radius-xs q-pa-md">
                        <div class="text-caption text-uppercase text-grey q-mb-sm">discussions opened per {{ bucketUnitLabel }}</div>
                        <apexchart type="area" height="220" :options="volumeChartOptions" :series="volumeChartSeries" />
                    </q-card>
                    <q-card flat class="dp-panel custom-border radius-xs q-pa-md">
                        <div class="text-caption text-uppercase text-grey q-mb-sm">comments per {{ bucketUnitLabel }}</div>
                        <apexchart type="line" height="220" :options="commentsChartOptions" :series="commentsChartSeries" />
                    </q-card>
                </div>
            </div>

            <div class="dp-rail">
                <q-card flat class="dp-rail-card">
                    <div class="dp-rail-head">
                        <div class="row items-center justify-between no-wrap q-mb-sm">
                            <div class="row items-baseline q-gutter-xs">
                                <div class="text-h6 text-capitalize">discussions</div>
                                <div class="text-caption text-grey">{{ filteredDiscussions.length }} of {{ discussions.length }}</div>
                            </div>
                            <q-btn icon="bi-plus-lg" no-caps v-if="isSupervisor" unelevated size="sm" color="primary" label="add" class="text-capitalize" @click="openCreateDialog">
                                <q-tooltip>Start a new discussion</q-tooltip>
                            </q-btn>
                        </div>
                        <q-input outlined dense v-model="search" placeholder="Search title or description..." class="dp-search q-mb-sm">
                            <template v-slot:prepend><q-icon name="bi-search" size="xs" /></template>
                        </q-input>
                        <div v-if="attnFilter" class="q-mb-sm">
                            <q-btn no-caps unelevated size="sm" icon-right="bi-x" :label="ATTN_LABEL[attnFilter]" class="dp-chip dp-chip--active" @click="attnFilter = null" />
                        </div>
                        <div class="row q-gutter-xs">
                            <q-btn no-caps unelevated size="sm" label="All" class="dp-chip" :class="statusFilter === 'all' ? 'dp-chip--active' : ''" @click="statusFilter = 'all'" />
                            <q-btn no-caps unelevated size="sm" label="Open" class="dp-chip" :class="statusFilter === 'open' ? 'dp-chip--active' : ''" @click="statusFilter = 'open'" />
                            <q-btn no-caps unelevated size="sm" label="Closed" class="dp-chip" :class="statusFilter === 'closed' ? 'dp-chip--active' : ''" @click="statusFilter = 'closed'" />
                        </div>
                    </div>
                    <q-separator />
                    <div class="dp-rail-list" ref="railListRef" @scroll="onRailScroll">
                        <div
                            v-for="d in filteredDiscussions" :key="d.id"
                            class="dp-list-item" :class="d.status === 'open' ? (d.isExpired ? 'sev-warn' : 'sev-good') : 'sev-flat'"
                            @click="openDetail(d)"
                        >
                            <div class="row items-center justify-between no-wrap">
                                <div class="text-caption text-weight-bold text-uppercase"><q-icon name="bi-chat-left-text" size="12px" class="q-mr-xs" />{{ d.commentCount || 0 }} {{ d.commentCount === 1 ? 'comment' : 'comments' }}</div>
                                <div class="text-caption text-grey">{{ moment(d.createdAt).fromNow() }}</div>
                            </div>
                            <div class="text-body2 text-weight-medium q-mt-xs dp-title">{{ d.title }}</div>
                            <div class="row items-center q-gutter-xs q-mt-xs">
                                <span class="dp-pill" :style="statusPillStyle(d)">{{ d.status === 'open' && d.isExpired ? 'expired' : d.status }}</span>
                                <span class="dp-pill dp-pill--office" v-for="o in d.offices" :key="o.id">{{ o.alias || o.name }}</span>
                                <span class="dp-pill dp-pill--warn" v-if="!d.offices?.length"><q-icon name="bi-diagram-3" size="11px" /> needs an office</span>
                                <span v-if="d.status === 'open' && d.expiresAt" class="text-caption text-grey dp-ends">ends {{ moment(d.expiresAt).format('MMM DD') }}</span>
                            </div>
                        </div>
                        <div v-if="loading" class="dp-list-empty">
                            <q-spinner-ios size="1.5em" />
                            <div class="text-caption text-uppercase q-mt-sm">loading discussions...</div>
                        </div>
                        <EmptyState
                            v-if="!loading && !filteredDiscussions.length" rail icon="bi-chat-left-text" title="No discussions found"
                            hint="Try another search or status."
                        />
                    </div>
                    <q-btn
                        v-if="showBackToTop"
                        round unelevated color="primary" icon="bi-arrow-up" size="sm"
                        class="dp-back-to-top" @click="scrollRailToTop"
                    >
                        <q-tooltip>Back to top</q-tooltip>
                    </q-btn>
                </q-card>
            </div>
        </div>

        <!-- Create discussion -->
        <PreferenceDialog
            v-model="createDialog" eyebrow="public discussion · started by staff" title="new discussion"
            :pages="pages" :page="page" :info="current" :checks="checks" :problems="formError ? [formError] : []" :issues="saveIssues.issues.value"
            :lock-hint="!stepDone(page) && page !== 'review'" submit-label="submit" :loading="saving" :show-step="false"
            @go="go" @step="stepBy" @submit="createDiscussion"
        >
                <div v-show="page === 'topic'" class="rc-block cc-fill">
                    <div class="rc-block-title">the topic</div>
                    <div class="rc-cap" :class="{ 'rc-cap--bad': formError && !form.title.trim() }">{{ formError && !form.title.trim() ? 'a title is required' : 'title' }}</div>
                    <q-input dense v-model="form.title" outlined placeholder="What should residents talk about?" :error="!!formError && !form.title.trim()" no-error-icon hide-bottom-space />
                    <div class="rc-cap q-mt-md">description (optional)</div>
                    <q-input dense v-model="form.description" type="textarea" autogrow rows="3" outlined hide-bottom-space class="cc-textarea" placeholder="Give the context: what is being decided, and what you would like to hear..." />
                    <div class="rc-field-foot"><span>The title and description decide which office it is sent to.</span><span>{{ form.description.trim().length }}</span></div>
                </div>
                <div v-show="page === 'schedule'" class="rc-block">
                    <div class="rc-block-title">when it ends<span class="rc-count">optional</span></div>
                    <div class="rc-cap">pick the last day it takes comments, or leave it open</div>
                    <DateInput v-model="form.expiresAt" :options="futureDateOptions" clearable placeholder="No end date" style="max-width: 340px;" />
                    <div class="row items-center q-mt-sm">
                        <q-btn flat no-caps size="sm" color="primary" icon="bi-x-circle" label="no end date" :disable="!form.expiresAt" @click="form.expiresAt = ''" />
                        <span class="text-caption text-grey q-ml-sm">{{ form.expiresAt ? 'Closes after ' + moment(form.expiresAt, 'YYYY-MM-DD').format('MMMM DD, YYYY') : 'It stays open until a supervisor closes it.' }}</span>
                    </div>
                </div>
                <div v-if="page === 'review'" class="rc-block">
                    <div class="rc-block-title">about to be created</div>
                    <div class="rc-facts">
                        <div v-for="row in reviewFacts" :key="row.label" class="rc-fact" :class="{ 'rc-fact--top': row.wrap }">
                            <span class="rc-ico" :class="`rc-ico--${row.tone}`"><q-icon :name="row.icon" size="16px" /></span>
                            <span class="rc-fact-text">
                                <span class="rc-fact-label">{{ row.label }}</span>
                                <span class="rc-fact-value" :class="{ 'rc-fact-value--wrap': row.wrap }">{{ row.value || 'Not given' }}</span>
                            </span>
                            <q-space />
                            <q-btn flat no-caps size="sm" color="primary" label="Change" @click="go(row.page)" />
                        </div>
                    </div>
                </div>
            <div v-if="page === 'review'" class="cc-note">
                <q-icon name="bi-info-circle" size="16px" />
                <span>It is sent to the office(s) whose mandate it concerns, from what is written. You can change that afterwards under Manage.</span>
            </div>
        </PreferenceDialog>

        <!-- Detail -->
        <q-dialog v-model="detailDialog" persistent class="dialog dialog--wide">
            <q-card>
                <q-card-section class="row items-center no-wrap">
                    <div>
                        <div class="text-caption">public discussion &middot; topic detail</div>
                        <div class="text-h5 text-capitalize">{{ selected?.title }}</div>
                    </div>
                    <q-space />
                    <q-btn unelevated round flat icon="bi-x-circle" v-close-popup />
                </q-card-section>

                <q-card-section class="col rc-split">
                    <aside class="rc-side rc-side--nav">
                        <template v-for="(n, i) in detailNavs" :key="n.tab">
                            <div v-if="i === 1" class="rc-side-title">Discussion</div>
                            <button type="button" class="rc-side-item" :class="{ 'rc-side-item--on': detailTab === n.tab }" @click="detailTab = n.tab">
                                <q-icon :name="n.icon" />
                                <span>{{ n.label }}</span>
                                <b v-if="n.count">{{ n.count }}</b>
                            </button>
                        </template>
                    </aside>

                    <div class="rc-main rc-detail">
                        <!-- ===== overview: the same page as the feedback window ===== -->
                        <div v-if="detailTab === 'overview'" class="rc-page rc-page--details">
                            <div class="rc-pg-main">
                                <div class="dv">
                                    <div class="rc-block dv-top">
                                        <div class="rc-block-title">overview</div>
                                        <div class="dv-tiles">
                                            <div class="rc-tile"><span class="rc-ico rc-ico--blue"><q-icon name="bi-flag" size="18px" /></span><span class="rc-tile-text"><span class="rc-tile-label">status</span><span class="rc-tile-value text-uppercase">{{ statusText }}</span><span class="rc-tile-sub">{{ statusSub }}</span></span></div>
                                            <div class="rc-tile"><span class="rc-ico rc-ico--teal"><q-icon name="bi-calendar-check" size="18px" /></span><span class="rc-tile-text"><span class="rc-tile-label">opened</span><span class="rc-tile-value">{{ selected?.createdAt ? moment(selected.createdAt).fromNow() : '—' }}</span><span class="rc-tile-sub">{{ selected?.createdAt ? moment(selected.createdAt).format('MMM DD, YYYY') : '' }}</span></span></div>
                                            <div class="rc-tile" :class="{ 'rc-tile--warn': selected?.isExpired }"><span class="rc-ico rc-ico--amber"><q-icon name="bi-hourglass-split" size="18px" /></span><span class="rc-tile-text"><span class="rc-tile-label">ends</span><span class="rc-tile-value">{{ selected?.expiresAt ? moment(selected.expiresAt).fromNow() : 'no end date' }}</span><span class="rc-tile-sub">{{ selected?.expiresAt ? moment(selected.expiresAt).format('MMM DD, YYYY') : 'open until closed' }}</span></span></div>
                                            <div class="rc-tile"><span class="rc-ico rc-ico--purple"><q-icon name="bi-diagram-3" size="18px" /></span><span class="rc-tile-text"><span class="rc-tile-label">handled by</span><span class="rc-tile-value">{{ selected?.offices?.length || 0 }} {{ (selected?.offices?.length || 0) === 1 ? 'office' : 'offices' }}</span><span class="rc-tile-sub">{{ (selected?.offices || []).map(o => o.alias || o.name).join(', ') || 'not assigned yet' }}</span></span></div>
                                            <div class="rc-tile"><span class="rc-ico rc-ico--red"><q-icon name="bi-chat-dots" size="18px" /></span><span class="rc-tile-text"><span class="rc-tile-label">comments</span><span class="rc-tile-value">{{ respTotal }}</span><span class="rc-tile-sub">{{ lastRespLine }}</span></span></div>
                                        </div>
                                        <div class="dv-path">
                                            <div class="fi-steps">
                                                <div v-for="st in progressSteps" :key="st.label" class="fi-step" :class="{ 'fi-step--done': st.state === 'done', 'fi-step--now': st.state === 'now', 'fi-step--bad': st.state === 'bad' }">
                                                    <span class="fi-dot"><q-icon :name="st.state === 'done' ? 'bi-check-lg' : (st.state === 'bad' ? 'bi-x-lg' : st.icon)" size="14px" /></span>
                                                    <span class="fi-lbl">{{ st.label }}</span>
                                                </div>
                                            </div>
                                            <div class="dv-remark" v-if="actionsHint">
                                                <q-icon name="bi-info-circle-fill" size="14px" />
                                                <span>{{ actionsHint }}</span>
                                            </div>
                                        </div>
                                    </div>

                                    <div class="dv-cols">
                                        <div class="dv-col">
                                            <div class="rc-block dv-report">
                                                <div class="rc-block-title">the topic</div>
                                                <div class="row items-center no-wrap q-mb-sm">
                                                    <q-avatar size="40px" color="primary" text-color="white">{{ creatorInitials }}</q-avatar>
                                                    <div class="q-ml-sm">
                                                        <div class="text-weight-bold text-capitalize">{{ creatorName(selected) }}</div>
                                                        <div class="text-caption text-grey">opened it {{ selected?.createdAt ? moment(selected.createdAt).fromNow() : '' }}</div>
                                                    </div>
                                                </div>
                                                <read-more v-if="selected?.description" :rows="4" moreText="See More" lessText="See Less">{{ selected.description }}</read-more>
                                                <div v-else class="text-caption text-grey">No description was left.</div>
                                            </div>

                                        </div>
                                        <div class="dv-col">
                                            <div class="rc-block dv-details">
                                                <div class="rc-block-title">details</div>
                                                <div class="rc-facts">
                                                    <div class="rc-fact dv-fact"><span class="rc-ico rc-ico--blue"><q-icon name="bi-person" size="16px" /></span><span class="rc-fact-text"><span class="rc-fact-label">opened by</span><span class="rc-fact-value text-capitalize">{{ creatorName(selected) }}</span></span></div>
                                                    <div class="rc-fact dv-fact"><span class="rc-ico rc-ico--teal"><q-icon name="bi-calendar-check" size="16px" /></span><span class="rc-fact-text"><span class="rc-fact-label">opened</span><span class="rc-fact-value">{{ formatDate(selected?.createdAt) }}</span></span></div>
                                                    <div class="rc-fact dv-fact"><span class="rc-ico rc-ico--amber"><q-icon name="bi-calendar-event" size="16px" /></span><span class="rc-fact-text"><span class="rc-fact-label">ends</span><span class="rc-fact-value">{{ selected?.expiresAt ? formatDate(selected.expiresAt) : 'No end date' }}</span></span></div>
                                                    <div class="rc-fact dv-fact"><span class="rc-ico rc-ico--purple"><q-icon name="bi-chat-dots" size="16px" /></span><span class="rc-fact-text"><span class="rc-fact-label">comments</span><span class="rc-fact-value">{{ respTotal }}</span></span></div>
                                                </div>
                                            </div>
                                        </div>
                                    </div>
                                </div>
                            </div>
                            <!-- the right-hand panel, like the feedback window: who is handling it -->
                            <div class="rc-pg-side">
                                <div class="rc-panel">
                                    <div class="rc-cap av-cap">handled by<span class="rc-count">{{ selected?.offices?.length || 0 }}</span></div>
                                    <div v-if="selected?.offices?.length" class="dv-offs">
                                        <div v-for="o in selected.offices" :key="o.id" class="dv-off">
                                            <div class="dv-off-top">
                                                <span class="rc-code rc-code--solid rc-off-code">{{ o.alias || o.name }}</span>
                                                <q-space /><span class="dv-off-name">{{ o.name }}</span>
                                            </div>
                                            <div v-if="o.reason || o.assignmentReason" class="rc-off-why"><q-icon name="bi-robot" size="13px" /><span>{{ o.reason || o.assignmentReason }}</span></div>
                                        </div>
                                    </div>
                                    <div v-else class="rc-empty rc-empty--sm">
                                        <q-icon name="bi-diagram-3" size="28px" />
                                        <div class="rc-empty-t">Not assigned yet</div>
                                    </div>
                                </div>
                            </div>
                        </div>

                        <!-- ===== comments: your comment on the left, what has been said on the right ===== -->
                        <div v-if="detailTab === 'comments'" class="rc-page rc-page--responses">
                            <div v-if="canComment" id="cd-foot" class="rc-pg-foot"><q-space /></div>
                            <div class="rc-pg-main">
                                <div v-if="isMonitoring" class="rc-block">
                                    <EmptyState compact icon="bi-eye" title="View only" hint="Monitoring accounts can read this discussion but not comment." />
                                </div>
                                <div v-else-if="selected?.status === 'closed' || selected?.isExpired" class="rc-block">
                                    <EmptyState compact icon="bi-lock" title="Closed to new comments" hint="This discussion is closed, so nothing more can be added." />
                                </div>
                                <div v-else class="rc-block rc-m-compose">
                                    <div class="rc-block-title">your comment</div>
                                    <div class="rc-reply">
                                        <div class="rc-reply-grow">
                                            <q-input dense v-model="commentContent" type="textarea" autogrow rows="3" :input-style="{ resize: 'none' }" outlined hide-bottom-space class="rc-reply-text" placeholder="Add to the discussion..." />
                                        </div>
                                    </div>
                                    <Teleport defer to="#cd-foot"><q-btn icon="bi-check-lg" no-caps unelevated color="primary" label="submit" class="rc-send rc-reply-send" :disable="!commentContent.trim()" :loading="commentLoading" @click="submitComment" /></Teleport>
                                </div>
                            </div>
                            <div class="rc-pg-side">
                                <div class="rc-panel rc-m-thread">
                                    <div class="rc-cap av-cap">comments &middot; latest first<span class="rc-count">{{ respTotal }}</span></div>
                                    <div v-if="sortedComments.length" class="rsp-list">
                                        <div v-for="c in sortedComments" :key="c.id" class="rsp">
                                            <div class="rsp-head">
                                                <q-avatar size="34px" color="primary" text-color="white">{{ (c.authorName || '?').split(' ').map(w => w[0]).join('').slice(0, 2).toUpperCase() }}</q-avatar>
                                                <div class="rsp-who">
                                                    <div class="rsp-name">{{ c.authorName }}</div>
                                                    <div class="rsp-date">{{ formatDate(c.createdAt) }}</div>
                                                </div>
                                            </div>
                                            <div class="rsp-body"><div class="rc-msg">{{ c.content }}</div></div>
                                        </div>
                                    </div>
                                    <div v-else class="rc-empty">
                                        <q-icon name="bi-chat-dots" size="36px" />
                                        <div class="rc-empty-t">No comments yet</div>
                                        <div class="rc-empty-d">Be the first to add to this discussion.</div>
                                    </div>
                                </div>
                            </div>
                        </div>

                        <!-- ===== manage: the same pages as the feedback window ===== -->
                        <div v-if="detailTab === 'manage' && isSupervisor" class="rc-page rc-page--manage">
                            <div v-if="manageType" id="cd-foot" class="rc-pg-foot">
                                <q-btn flat no-caps color="grey-8" icon="bi-x-lg" label="Cancel" @click="manageType = null"><q-tooltip>Leave this and go back to the choices</q-tooltip></q-btn>
                                <q-space />
                            </div>

                            <!-- what to do -->
                            <div v-if="!manageType" class="rc-pg-main">
                                <div class="rc-block">
                                    <div class="rc-block-title">what would you like to do with this discussion?<span class="rc-block-note">Nothing changes until you confirm it. Every change is logged under the trail.</span></div>
                                    <div class="wz-types">
                                        <div v-for="t in manageTypes" :key="t.value" class="wz-type" @click="manageType = t.value">
                                            <div class="wz-type-icon" :style="{ background: t.bg, color: t.color }"><q-icon :name="t.icon" size="20px" /></div>
                                            <div class="col">
                                                <div class="wz-type-title">{{ t.label }}</div>
                                                <div class="wz-type-hint">{{ t.hint }}</div>
                                            </div>
                                        </div>
                                    </div>
                                </div>
                            </div>

                            <div v-if="manageType" class="rc-pg-main">
                                <!-- assign the offices -->
                                <div v-if="manageType === 'assign'" class="rc-block rc-m-assign">
                                    <div class="rc-block-title">assignment <span class="text-lowercase" style="font-weight: 600; letter-spacing: 0;">&middot; pick every office that should handle this</span></div>
                                    <AiAssistCard
                                        compact class="q-mb-sm" :loading="suggestLoading" :title="suggestionsChecked ? 'Suggest the offices again' : 'Suggest the offices with AI'"
                                        sub="Matches this discussion to each office's mandate" busy-title="Reading the mandates..." @click="loadSuggestions"
                                    />
                                    <div class="text-caption text-grey q-mb-sm" v-if="suggestionsChecked && !suggestions.length">
                                        No confident suggestion: the AI could not match this discussion to any office's mandate.
                                    </div>
                                    <div class="rc-codes">
                                        <button
                                            v-for="o in officeOptions" :key="o.value" type="button"
                                            class="rc-codepill" :class="{ 'rc-codepill--on': selectedOfficeIds.includes(o.value) }"
                                            @click="toggleOffice(o.value)"
                                        >
                                            <q-icon v-if="selectedOfficeIds.includes(o.value)" name="bi-check-lg" size="13px" />
                                            <span>{{ o.label }}</span>
                                            <q-icon v-if="suggestedOfficeIds.has(o.value)" name="bi-stars" size="12px" class="rc-codepill-ai" />
                                            <q-tooltip>{{ o.name || o.label }}<template v-if="suggestedOfficeIds.has(o.value)"> &middot; AI-suggested</template></q-tooltip>
                                        </button>
                                    </div>
                                    <Teleport defer to="#cd-foot"><q-btn icon="bi-check-lg" no-caps unelevated color="primary" class="rc-send rc-reply-send" label="submit" :loading="reassignLoading" @click="submitReassign" /></Teleport>
                                </div>

                                <!-- close or reopen -->
                                <div v-else class="rc-block">
                                    <div class="rc-block-title">what happens</div>
                                    <div class="wf-effects">
                                        <div v-for="e in statusEffects" :key="e.title" class="wf-effect">
                                            <span class="rc-ico" :class="'rc-ico--' + e.tone"><q-icon :name="e.icon" size="17px" /></span>
                                            <div><b>{{ e.title }}</b><span>{{ e.text }}</span></div>
                                        </div>
                                    </div>
                                    <Teleport defer to="#cd-foot"><q-btn icon="bi-check-lg" no-caps unelevated :color="statusAction === 'close' ? 'negative' : 'positive'" class="rc-send rc-reply-send" label="submit" :loading="statusLoading" @click="toggleStatus(statusAction)" /></Teleport>
                                </div>
                            </div>

                            <!-- the right-hand panel: the trail before a choice, what the choice touches after it -->
                            <div v-if="!manageType" class="rc-pg-side">
                                <div class="rc-panel rc-panel--fill">
                                    <RecordTrail
                                        module="discussion" :entity-id="selected?.id" :created-at="selected?.createdAt || ''" :show-link="false"
                                        icon="bi-people" :headline="trailHeadline" :subline="`opened by ${creatorName(selected)}`" :status="trailStatus" :facts="trailFacts"
                                    />
                                </div>
                            </div>
                            <div v-else class="rc-pg-side">
                                <div v-if="manageType === 'assign'" class="rc-panel">
                                    <div class="rc-cap av-cap">handled by now<span class="rc-count">{{ selected?.offices?.length || 0 }}</span></div>
                                    <div v-if="!selected?.offices?.length" class="rt-empty">
                                        <q-icon name="bi-diagram-3" size="26px" />
                                        <b>No office yet</b>
                                        <span>No office is handling this at the moment.</span>
                                    </div>
                                    <div v-else class="rc-chosen">
                                        <span v-for="o in selected.offices" :key="o.id" class="rc-code rc-code--solid rc-off-code">{{ o.alias || o.name }}</span>
                                    </div>
                                </div>
                                <div v-if="manageType === 'assign'" class="rc-panel">
                                    <div class="rc-cap av-cap">after saving<span class="rc-count">{{ selectedOfficeIds.length }}</span></div>
                                    <div v-if="!selectedOfficeIds.length" class="rt-empty">
                                        <q-icon name="bi-diagram-3" size="26px" />
                                        <b>No office chosen</b>
                                        <span>The offices you pick will be listed here. With none, it is unassigned.</span>
                                    </div>
                                    <template v-else>
                                        <div class="rc-chosen">
                                            <span v-for="o in officeOptions.filter(x => selectedOfficeIds.includes(x.value))" :key="o.value" class="rc-chip-sel">
                                                <span>{{ o.label }}</span>
                                                <q-icon v-if="suggestedOfficeIds.has(o.value)" name="bi-stars" size="11px" class="rc-chip-ai" />
                                                <button type="button" class="rc-chip-x" @click="toggleOffice(o.value)"><q-icon name="bi-x-lg" size="10px" /></button>
                                            </span>
                                        </div>
                                        <div v-for="o in officesWithReason.filter(x => selectedOfficeIds.includes(x.value))" :key="'why' + o.value" class="rc-why">
                                            <span class="rc-code">{{ o.label }}</span>
                                            <span>{{ reasonsByOffice[o.value] }}</span>
                                        </div>
                                    </template>
                                </div>
                                <div v-if="manageType !== 'assign'" class="rc-panel">
                                    <div class="rc-cap av-cap">discussion</div>
                                    <div class="rt-facts">
                                        <div v-for="fct in trailFacts" :key="fct.label" class="rt-fact">
                                            <q-icon :name="fct.icon" size="14px" />
                                            <span class="rt-fact-l">{{ fct.label }}</span>
                                            <b :class="{ 'rt-fact-dim': fct.dim }">{{ fct.value }}</b>
                                        </div>
                                    </div>
                                </div>
                            </div>
                        </div>
                    </div>
                </q-card-section>

                <q-inner-loading :showing="detailLoading">
                    <q-spinner-oval />
                </q-inner-loading>
            </q-card>
        </q-dialog>
    </div>
</template>

<script setup>
import PreferenceDialog from 'src/components/PreferenceDialog.vue';
import DateInput from 'src/components/DateInput.vue';
import RecordTrail from 'src/components/RecordTrail.vue';
import { esc } from 'src/utils/escape';
import EmptyState from 'src/components/EmptyState.vue';
import AiAssistCard from 'src/components/AiAssistCard.vue';
import { ref, computed, onMounted, watch } from 'vue';
import { api } from 'src/boot/axios';
import moment from 'moment';
import { Toast } from 'src/boot/sweetalert';
import Swal from 'sweetalert2/dist/sweetalert2.js';
import { useAuthStore } from 'src/stores/auth-store';
import Apexchart from 'vue3-apexcharts';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';
import { useSaveIssues } from 'src/composables/useSaveIssues';
import { followSharedPeriod } from 'src/utils/sharedPeriod';

const AuthStore = useAuthStore();
// isSupervisor gates TRANSACTIONS (create/close/reopen/reassign) — monitoring excluded on
// purpose. canViewAll gates system-wide READ-ONLY panels — monitoring gets the same visibility.
const isSupervisor = computed(() => ['super', 'admin'].includes(AuthStore.user?.role));
const canViewAll = computed(() => ['super', 'admin', 'monitoring'].includes(AuthStore.user?.role));
const isMonitoring = computed(() => AuthStore.user?.role === 'monitoring');

// Shuffled fresh on every page load so charts don't render in the exact same color order every
// visit — same 10-color theme (5 distinct, repeated 3x below to match the array length every
// multi-item chart on this page already expects), just randomized which color lands where.
// Multi-item charts (donuts, multi-series bar) still pass the whole array — Apex assigns one
// color per slice/series positionally. nextChartColor() hands single-series charts one color
// each, in round-robin order through the shuffled set, so two single-series charts on this page
// never coincidentally land on the same color.
const shuffleColors = (arr) => {
    const a = [...arr];
    for (let i = a.length - 1; i > 0; i--) {
        const j = Math.floor(Math.random() * (i + 1));
        [a[i], a[j]] = [a[j], a[i]];
    }
    return a;
};
const SHUFFLED_COLORS = shuffleColors(['#68AFF1', '#DB812C', '#EEC336', '#004283', '#4CAF7D']);
const CHART_PALETTE = [...SHUFFLED_COLORS, ...SHUFFLED_COLORS, ...SHUFFLED_COLORS];
let _nextColorIdx = 0;
const nextChartColor = () => SHUFFLED_COLORS[_nextColorIdx++ % SHUFFLED_COLORS.length];

const formatDate = (timestamp) => timestamp ? moment(timestamp).format('MMM DD, YYYY hh:mm A') : '—';
const creatorName = (d) => {
    const c = d?.creator;
    const name = `${c?.firstname || ''} ${c?.lastname || ''}`.trim();
    return name || 'Staff';
};

/* -------------------- list + filters -------------------- */

const loading = ref(false);
const discussions = ref([]);
const scopeLabel = ref('');
const search = ref('');
const statusFilter = ref('all');
// Server-computed, not derivable from the discussion list alone — see getAllDiscussions' `stats`.
const stats = ref({ avgTimeToFirstCommentMinutes: null, commentAuthorMix: [], reopenRate: null });

// Floating "back to top" for the discussion rail — same idiom as ComplaintPage.vue's .cp-rail-list.
const railListRef = ref(null);
const showBackToTop = ref(false);
const onRailScroll = (event) => {
    showBackToTop.value = event.target.scrollTop > 400;
};
const scrollRailToTop = () => {
    railListRef.value?.scrollTo({ top: 0, behavior: 'smooth' });
};

// Picks minutes/hours/days by magnitude — same convention as ComplaintPage.vue's
// formatResolutionTime, minutes in from the backend this time rather than days.
const formatLag = (minutes) => {
    if (minutes == null) return '—';
    if (minutes < 60) return Math.round(minutes) + 'm';
    const hours = minutes / 60;
    if (hours < 24) return (Math.round(hours * 10) / 10) + 'h';
    return (Math.round(hours / 24 * 10) / 10) + 'd';
};

/* -------------------- period / year (Complaint/Feedback pattern) -------------------- */

const analyticsPeriod = ref('year'); // 'week' | 'month' | 'year'
const currentYear = new Date().getFullYear();
const analyticsYear = ref(currentYear);
followSharedPeriod(analyticsPeriod, analyticsYear); // what is picked here is kept for the other pages
const analyticsRangeLabel = ref('');
const bucketUnitLabel = computed(() => analyticsPeriod.value === 'week' ? 'day' : analyticsPeriod.value === 'month' ? 'week' : 'month');

const filteredDiscussions = computed(() => {
    const term = search.value.trim().toLowerCase();
    return discussions.value.filter(d => {
        if (statusFilter.value !== 'all' && d.status !== statusFilter.value) return false;
        if (attnFilter.value && !ATTN[attnFilter.value](d)) return false;
        if (!term) return true;
        return (d.title || '').toLowerCase().includes(term) || (d.description || '').toLowerCase().includes(term);
    });
});

const openCount = computed(() => discussions.value.filter(d => d.status === 'open').length);
const closedCount = computed(() => discussions.value.filter(d => d.status === 'closed').length);
const expiredCount = computed(() => discussions.value.filter(d => d.isExpired).length);
const totalComments = computed(() => discussions.value.reduce((sum, d) => sum + (d.commentCount || 0), 0));
const avgComments = computed(() => discussions.value.length ? (totalComments.value / discussions.value.length).toFixed(1) : '0.0');
// Never auto-matched (or manually cleared) to any office — the queue a supervisor works from to
// route it manually, same idea as Complaint's "needs assignment" KPI.
const unassignedCount = computed(() => discussions.value.filter(d => !d.offices?.length).length);
const expiringSoonCount = computed(() => discussions.value.filter(d => {
    if (d.status !== 'open' || d.isExpired || !d.expiresAt) return false;
    return moment(d.expiresAt).diff(moment(), 'days') <= 7;
}).length);


// ---- "needs attention": the tiles on the overview double as filters of the list on the right
const attnFilter = ref(null);
const toggleAttn = (key) => {
    attnFilter.value = attnFilter.value === key ? null : key;
    statusFilter.value = 'all';
};
const isExpiring = (x) => x.status === 'open' && !x.isExpired && !!x.expiresAt && moment(x.expiresAt).diff(moment(), 'days') <= 7;
const ATTN = {
    unassigned: (x) => !x.offices?.length,
    expiring: isExpiring,
    expired: (x) => !!x.isExpired,
    quiet: (x) => x.status === 'open' && !x.commentCount,
};
const ATTN_LABEL = { unassigned: 'Unassigned', expiring: 'Ending soon', expired: 'Past the end date', quiet: 'No comments yet' };
const quietCount = computed(() => discussions.value.filter(ATTN.quiet).length);
const attnTone = (n, tone = 'bad') => (n > 0 ? 'ov-attn--' + tone : 'ov-attn--zero');
const share = (n) => (discussions.value.length ? Math.round((n / discussions.value.length) * 100) : 0);
const totalResp = computed(() => discussions.value.reduce((sum, x) => sum + (x.commentCount || 0), 0));
const avgResp = computed(() => (discussions.value.length ? (totalResp.value / discussions.value.length).toFixed(1) : '0.0'));

const standRows = computed(() => {
    const open = discussions.value.filter(x => x.status === 'open');
    const expired = open.filter(x => x.isExpired).length;
    const soon = open.filter(isExpiring).length;
    const running = open.length - expired - soon;
    const closed = discussions.value.filter(x => x.status === 'closed').length;
    return [
        { label: 'Open and running', sub: 'taking comments', count: running, color: '#1C8A3B' },
        { label: 'Ending within 7 days', sub: 'closes by itself', count: soon, color: '#FFC900' },
        { label: 'Past the end date', sub: 'no longer takes comments', count: expired, color: '#C10015' },
        { label: 'Closed', sub: 'by a supervisor', count: closed, color: '#B8C2D4' },
    ].map(r => ({ ...r, pct: share(r.count) }));
});
const topRows = computed(() => {
    const rows = [...discussions.value].filter(x => x.commentCount > 0).sort((a, b) => b.commentCount - a.commentCount).slice(0, 5);
    const max = rows.length ? rows[0].commentCount : 1;
    return rows.map(x => ({ ...x, label: x.title, count: x.commentCount, pct: Math.round((x.commentCount / max) * 100) }));
});
const officeRows = computed(() => {
    const by = {};
    discussions.value.forEach(x => (x.offices || []).forEach(o => { const l = o.alias || o.name; by[l] = (by[l] || 0) + 1; }));
    const rows = Object.entries(by).sort((a, b) => b[1] - a[1]).slice(0, 8);
    const max = rows.length ? rows[0][1] : 1;
    return rows.map(([label, count]) => ({ label, count, pct: Math.round((count / max) * 100) }));
});

const statusPillStyle = (d) => {
    if (!d) return {};
    if (d.status === 'open' && d.isExpired) return { background: '#FBF1D9', color: '#9A6B00' };
    if (d.status === 'open') return { background: '#E4F5E9', color: '#1C8A3B' };
    return { background: '#F6F9FC', color: '#8493AC' };
};

/* -------------------- charts (computed client-side from the loaded list) -------------------- */

const volumeChartSeries = ref([{ name: 'Opened', data: [] }]);
const volumeChartOptions = ref({
    chart: { type: 'area', toolbar: { show: false }, animations: { speed: 300 } },
    dataLabels: { enabled: false },
    stroke: { curve: 'smooth', width: 2 },
    fill: { type: 'gradient', gradient: { shadeIntensity: 1, opacityFrom: 0.35, opacityTo: 0.05 } },
    colors: [nextChartColor()],
    grid: { strokeDashArray: 4 },
    xaxis: { categories: [], labels: { style: { fontSize: '11px' } } },
    yaxis: { labels: { formatter: (v) => Math.round(v) } },
});

const statusChartSeries = ref([]);
const statusChartOptions = ref({
    chart: { type: 'pie' },
    labels: [],
    colors: CHART_PALETTE,
    legend: { position: 'bottom', fontSize: '11px' },
    dataLabels: { enabled: true },
});

const authorMixChartSeries = ref([]);
const authorMixChartOptions = ref({
    chart: { type: 'donut' },
    labels: [],
    colors: ['#204888', '#FFC900', '#68AFF1', '#B8C2D4', '#3E6BB5', '#9A6B00'],
    legend: { position: 'bottom', fontSize: '11px' },
    dataLabels: { enabled: false },
    stroke: { width: 2 },
    plotOptions: { pie: { donut: { size: '68%', labels: { show: true, total: { show: true, label: 'Comments', fontSize: '12px' } } } } },
});

const officeChartSeries = ref([{ name: 'Topics', data: [] }]);
const officeChartOptions = ref({
    chart: { type: 'bar', toolbar: { show: false } },
    plotOptions: { bar: { horizontal: true, borderRadius: 3, barHeight: '60%' } },
    dataLabels: { enabled: true },
    colors: [nextChartColor()],
    xaxis: { categories: [] },
});

// Comments over time — distinct from the "topics opened" volume above, this is the one that
// actually shows whether engagement is picking up or trailing off, independent of how many new
// topics happen to have been opened.
const commentsChartSeries = ref([{ name: 'Comments', data: [] }]);
const commentsChartOptions = ref({
    chart: { type: 'line', toolbar: { show: false } },
    stroke: { curve: 'smooth', width: 2 },
    dataLabels: { enabled: false },
    markers: { size: 3 },
    colors: [nextChartColor()],
    xaxis: { categories: [], labels: { style: { fontSize: '11px' } } },
    yaxis: { labels: { formatter: (v) => Math.round(v) } },
});

const topDiscussedSeries = ref([{ name: 'Comments', data: [] }]);
const topDiscussedOptions = ref({
    chart: { type: 'bar', toolbar: { show: false } },
    plotOptions: { bar: { horizontal: true, borderRadius: 3, barHeight: '60%' } },
    dataLabels: { enabled: true },
    colors: [nextChartColor()],
    xaxis: { categories: [] },
});

// Adaptive bucketing, same convention as ComplaintController/FeedbackController's server-side
// trend charts — daily across a week, weekly across a month, monthly across a year — but computed
// client-side here since the whole (already period-filtered) discussion list is on hand already.
const buildBucketDefs = () => {
    const ref_ = analyticsYear.value === currentYear ? moment() : moment(`${analyticsYear.value}-12-31`, 'YYYY-MM-DD').endOf('day');
    if (analyticsPeriod.value === 'week') {
        const start = moment(ref_).startOf('isoWeek');
        return Array.from({ length: 7 }, (_, i) => {
            const day = moment(start).add(i, 'days');
            return { label: day.format('ddd D'), start: moment(day).startOf('day'), end: moment(day).endOf('day') };
        });
    }
    if (analyticsPeriod.value === 'year') {
        const start = moment(ref_).startOf('year');
        return Array.from({ length: 12 }, (_, i) => {
            const m = moment(start).add(i, 'months');
            return { label: m.format('MMM'), start: moment(m).startOf('month'), end: moment(m).endOf('month') };
        });
    }
    // month
    const start = moment(ref_).startOf('month');
    const weekSpan = Math.max(1, Math.ceil(moment(ref_).diff(start, 'days') / 7) + 1);
    return Array.from({ length: weekSpan }, (_, i) => {
        const w = moment(start).add(i, 'weeks');
        return { label: w.format('MMM D'), start: moment(w).startOf('day'), end: moment(w).add(6, 'days').endOf('day') };
    });
};

const applyCharts = () => {
    const bucketDefs = buildBucketDefs();
    const topicCounts = bucketDefs.map(() => 0);
    const commentCounts = bucketDefs.map(() => 0);
    discussions.value.forEach(d => {
        const created = moment(d.createdAt);
        const idx = bucketDefs.findIndex(b => created.isBetween(b.start, b.end, null, '[]'));
        if (idx >= 0) {
            topicCounts[idx]++;
            commentCounts[idx] += (d.commentCount || 0);
        }
    });
    volumeChartSeries.value = [{ name: 'Opened', data: topicCounts }];
    volumeChartOptions.value = {
        ...volumeChartOptions.value,
        xaxis: { ...volumeChartOptions.value.xaxis, categories: bucketDefs.map(b => b.label) }
    };
    commentsChartSeries.value = [{ name: 'Comments', data: commentCounts }];
    commentsChartOptions.value = {
        ...commentsChartOptions.value,
        xaxis: { ...commentsChartOptions.value.xaxis, categories: bucketDefs.map(b => b.label) }
    };

    statusChartSeries.value = [openCount.value, closedCount.value];
    statusChartOptions.value = { ...statusChartOptions.value, labels: ['Open', 'Closed'] };

    const byOffice = {};
    discussions.value.forEach(d => {
        (d.offices || []).forEach(o => {
            const label = o.alias || o.name;
            byOffice[label] = (byOffice[label] || 0) + 1;
        });
    });
    const sortedOffices = Object.entries(byOffice).sort((a, b) => b[1] - a[1]).slice(0, 8);
    officeChartSeries.value = [{ name: 'Topics', data: sortedOffices.map(([, count]) => count) }];
    officeChartOptions.value = { ...officeChartOptions.value, xaxis: { ...officeChartOptions.value.xaxis, categories: sortedOffices.map(([label]) => label) } };

    const topDiscussed = [...discussions.value]
        .filter(d => d.commentCount > 0)
        .sort((a, b) => b.commentCount - a.commentCount)
        .slice(0, 8);
    topDiscussedSeries.value = [{ name: 'Comments', data: topDiscussed.map(d => d.commentCount) }];
    topDiscussedOptions.value = {
        ...topDiscussedOptions.value,
        xaxis: { ...topDiscussedOptions.value.xaxis, categories: topDiscussed.map(d => (d.title || '').length > 28 ? d.title.slice(0, 28) + '…' : d.title) }
    };
};

const loadDiscussions = async (opts = {}) => {
    // quiet: a live refresh loads the new data without showing the spinner
    if (!opts?.quiet) loading.value = true;
    try {
        const response = await api.get('/discussion', { params: { period: analyticsPeriod.value, year: analyticsYear.value } });
        discussions.value = response.data.data || [];
        scopeLabel.value = response.data.scope?.label || '';
        analyticsRangeLabel.value = response.data.range?.label || '';
        stats.value = response.data.stats || { avgTimeToFirstCommentMinutes: null, commentAuthorMix: [], reopenRate: null };
        const authorMix = stats.value.commentAuthorMix || [];
        authorMixChartSeries.value = authorMix.map(m => m.count);
        authorMixChartOptions.value = { ...authorMixChartOptions.value, labels: authorMix.map(m => m.label) };
        applyCharts();
    } catch (e) {
        console.error(e);
    } finally {
        loading.value = false;
    }
};

const setAnalyticsPeriod = (period) => {
    if (analyticsPeriod.value === period) return;
    analyticsPeriod.value = period;
    loadDiscussions();
};

const stepYear = (delta) => {
    const next = analyticsYear.value + delta;
    if (next > currentYear) return;
    analyticsYear.value = next;
    loadDiscussions();
};

/* -------------------- create -------------------- */

const createDialog = ref(false);
const form = ref({ title: '', description: '', expiresAt: '' });
const formError = ref('');
const saving = ref(false);

const futureDateOptions = (date) => date >= moment().format('YYYY/MM/DD');

const openCreateDialog = () => {
    form.value = { title: '', description: '', expiresAt: '' };
    formError.value = '';
    showErrors.value = false;
    page.value = 'topic';
    createDialog.value = true;
};

const showErrors = ref(false);
// What the create button checks: marks the problem in formError and returns false, or true when the form is fine.
const validateForm = () => {
    formError.value = '';
    if (!form.value.title.trim()) {
        formError.value = 'Title is required.';
        return false;
    }
    return true;
};

// Creating goes step by step: a step opens only once every step before it is complete.
const page = ref('topic');
const ORDER = ['topic', 'schedule', 'review'];
const stepDone = (key) => {
    if (key === 'topic') return !!form.value.title.trim();
    return true;
};
const isOpen = (key) => ORDER.slice(0, ORDER.indexOf(key)).every(stepDone);
const pages = computed(() => [
    { key: 'topic', open: isOpen('topic'), icon: 'bi-chat-quote', label: 'topic', state: formError.value && !form.value.title.trim() ? 'bad' : (stepDone('topic') ? 'ok' : '') },
    { key: 'schedule', open: isOpen('schedule'), icon: 'bi-calendar-event', label: 'schedule', state: form.value.expiresAt ? 'ok' : '' },
    { key: 'review', open: isOpen('review'), icon: 'bi-clipboard-check', label: 'review' },
]);
const pageIndex = computed(() => Math.max(0, ORDER.indexOf(page.value)));
const go = (key) => {
    if (isOpen(key)) page.value = key;
};
// what the server refuses on saving goes on its step (the steps list marks it) and the dialog opens the first one
const saveIssues = useSaveIssues({
    order: () => ORDER,
    goTo: key => { page.value = key; },
    pageOf: field => (field === 'expiresAt' ? 'schedule' : (field ? 'topic' : null)),
    pageOfText: text => (/expir|schedule|date/i.test(text) ? 'schedule' : (/title|description|topic/i.test(text) ? 'topic' : null)),
    clearOn: () => form.value,
});
const stepBy = (dir) => {
    const next = ORDER[pageIndex.value + dir];
    if (!next) return;
    // going forward asks the step you are on to be complete: what is missing is marked, and you stay
    if (dir > 0 && !stepDone(page.value)) {
        validateForm();
        return;
    }
    formError.value = '';
    page.value = next;
};
watch(() => form.value, () => { if (formError.value) validateForm(); }, { deep: true });
const PAGE_INFO = {
    topic: { icon: 'bi-chat-quote', bg: '#E5EEFC', fg: '#204888', title: 'The topic', hint: 'What residents should talk about.' },
    schedule: { icon: 'bi-calendar-event', bg: '#FFF1D6', fg: '#9A6B00', title: 'When it ends', hint: 'An end date, or leave it open.' },
    review: { icon: 'bi-clipboard-check', bg: '#EDE7F6', fg: '#5E35B1', title: 'Review it', hint: 'Check everything, then create it.' },
};
const current = computed(() => PAGE_INFO[page.value] || PAGE_INFO.topic);
const checks = computed(() => [
    { key: 'title', page: 'topic', required: true, ok: !!form.value.title.trim(), title: 'A title', detail: form.value.title.trim() || 'Say what it is about.' },
    { key: 'description', page: 'topic', required: false, ok: !!form.value.description.trim(), title: 'A description', detail: form.value.description.trim() ? `${form.value.description.trim().length} characters. Optional.` : 'Optional, but it helps the routing.' },
    { key: 'schedule', page: 'schedule', required: false, ok: !!form.value.expiresAt, title: 'An end date', detail: form.value.expiresAt ? moment(form.value.expiresAt, 'YYYY-MM-DD').format('MMMM DD, YYYY') : 'Optional. It stays open until closed.' },
]);
const reviewFacts = computed(() => [
    { label: 'Title', value: form.value.title.trim(), icon: 'bi-chat-quote', tone: 'blue', page: 'topic' },
    { label: 'Description', value: form.value.description.trim(), icon: 'bi-text-paragraph', tone: 'teal', page: 'topic', wrap: true },
    { label: 'Ends', value: form.value.expiresAt ? moment(form.value.expiresAt, 'YYYY-MM-DD').format('MMMM DD, YYYY') : 'No end date', icon: 'bi-calendar-event', tone: 'amber', page: 'schedule' },
]);

const createDiscussion = async () => {
    saveIssues.clear();
    if (!validateForm()) return;
    saving.value = true;
    try {
        await api.post('/discussion', {
            title: form.value.title,
            description: form.value.description,
            expiresAt: form.value.expiresAt ? moment(form.value.expiresAt, 'YYYY-MM-DD').endOf('day').toISOString() : null
        });
        createDialog.value = false;
        Toast.fire({ icon: 'success', html: '<div class="text-h6 text-bold text-uppercase">success!</div><div class="text-caption">Discussion created and routed.</div>' });
        loadDiscussions();
    } catch (e) {
        saveIssues.report(e, 'Unable to create discussion.');
    } finally {
        saving.value = false;
    }
};

/* -------------------- detail + office reassignment -------------------- */

const detailDialog = ref(false);
const detailLoading = ref(false);
const selected = ref(null);
const statusLoading = ref(false);

// whether this account can still add a comment (not view-only, and the discussion is still open)
const canComment = computed(() => !isMonitoring.value && !(selected.value?.status === 'closed' || selected.value?.isExpired));
const sortedComments = computed(() =>
    [...(selected.value?.comments || [])].sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt))
);

const officeOptions = ref([]); // [{ value: officeId, label }]
const loadOfficeOptions = async () => {
    try {
        const { data } = await api.get('/preference/office/getOffice');
        officeOptions.value = (data || []).map(o => ({ value: o.id, label: o.alias || o.name }));
    } catch (e) {
        console.error('Error loading offices:', e);
    }
};

const suggestions = ref([]);
const suggestLoading = ref(false);
const suggestionsChecked = ref(false);
const suggestedOfficeIds = computed(() => new Set(suggestions.value.map(s => s.officeId)));

const selectedOfficeIds = ref([]);

// the pages of the detail dialog
const detailTab = ref('overview');
const activeDetailNav = computed(() => detailNavs.value.find(n => n.tab === detailTab.value));
const detailNavs = computed(() => [
    { tab: 'overview', label: 'overview', icon: 'bi-grid' },
    { tab: 'comments', label: 'comments', icon: 'bi-chat-dots', count: selected.value?.comments?.length || 0 },
    ...(isSupervisor.value ? [{ tab: 'manage', label: 'manage', icon: 'bi-sliders' }] : []),
]);
const reasonsByOffice = ref({});
const reassignLoading = ref(false);
const officesWithReason = computed(() => officeOptions.value.filter(o => reasonsByOffice.value[o.value]));

const toggleOffice = (officeId) => {
    const idx = selectedOfficeIds.value.indexOf(officeId);
    if (idx >= 0) {
        selectedOfficeIds.value.splice(idx, 1);
        return;
    }
    selectedOfficeIds.value.push(officeId);
    const matched = suggestions.value.find(s => s.officeId === officeId);
    if (matched?.reason) reasonsByOffice.value[officeId] = matched.reason;
};

const loadSuggestions = async () => {
    if (!selected.value?.id) return;
    suggestLoading.value = true;
    suggestionsChecked.value = false;
    try {
        const response = await api.get(`/discussion/${selected.value.id}/suggest-office`);
        suggestions.value = response.data?.suggestions || [];
        suggestionsChecked.value = true;
        const ids = new Set(selectedOfficeIds.value);
        for (const s of suggestions.value) {
            ids.add(s.officeId);
            reasonsByOffice.value[s.officeId] = s.reason || '';
        }
        selectedOfficeIds.value = [...ids];
    } catch (e) {
        console.error('Error fetching office suggestion:', e);
        Toast.fire({ icon: 'error', html: '<div class="text-caption">Unable to get a suggestion right now.</div>' });
    } finally {
        suggestLoading.value = false;
    }
};

const submitReassign = async () => {
    if (!selected.value?.id) return;

    const names = selectedOfficeIds.value
        .map(oid => officeOptions.value.find(o => o.value === oid)?.label || `Office #${oid}`);
    const result = await Swal.fire({
        title: names.length ? 'Reassign this discussion?' : 'Clear this assignment?',
        html: names.length
            ? `Set the concerned office(s) to <b>${esc(names.join(', '))}</b>?`
            : `Remove every office from this discussion, leaving it unassigned?`,
        icon: 'warning',
        showCancelButton: true,
        confirmButtonText: names.length ? 'reassign' : 'clear',
        cancelButtonText: 'cancel',
        reverseButtons: true
    });
    if (!result.isConfirmed) return;

    reassignLoading.value = true;
    try {
        const offices = selectedOfficeIds.value.map(officeId => ({
            officeId,
            reason: reasonsByOffice.value[officeId] || undefined
        }));
        await api.patch(`/discussion/${selected.value.id}/office`, { offices });
        Toast.fire({ icon: 'success', html: '<div class="text-h6 text-bold text-uppercase">saved!</div><div class="text-caption">Office assignment updated.</div>' });
        await openDetail(selected.value);
        loadDiscussions();
    } catch (e) {
        console.error('Error reassigning discussion office:', e);
        Toast.fire({ icon: 'error', html: `<div class="text-caption">${e.response?.data?.message || 'Unable to reassign this discussion.'}</div>` });
    } finally {
        reassignLoading.value = false;
    }
};

// ---- the dialog's figures
const respTotal = computed(() => selected.value?.comments?.length || 0);
const statusText = computed(() => (selected.value?.status === 'open' && selected.value?.isExpired ? 'expired' : selected.value?.status || ''));
// the details in the panel next to Manage
const trailHeadline = computed(() => String(selected.value?.title || '').slice(0, 120));
const trailStatus = computed(() => {
    const t = statusText.value;
    return t ? { label: t, tone: t === 'open' ? 'ok' : (t === 'expired' ? 'warn' : 'off') } : null;
});
const trailFacts = computed(() => {
    const d = selected.value;
    if (!d) return [];
    const offices = (d.offices || []).map(o => o.alias || o.name).filter(Boolean);
    return [
        { label: 'Opened', value: d.createdAt ? moment(d.createdAt).format('MMM DD, YYYY') : '—', icon: 'bi-calendar-check' },
        { label: 'Ends', value: d.expiresAt ? moment(d.expiresAt).format('MMM DD, YYYY') : 'No end date', icon: 'bi-calendar-event', dim: !d.expiresAt },
        { label: 'Offices', value: offices.join(', ') || 'Not assigned', icon: 'bi-diagram-3', dim: !offices.length },
        { label: 'Comments', value: String(respTotal.value), icon: 'bi-chat-dots' },
        { label: 'Reopened', value: d.reopenCount ? `${d.reopenCount} time${d.reopenCount === 1 ? '' : 's'}` : 'Never', icon: 'bi-arrow-counterclockwise', dim: !d.reopenCount },
    ];
});

const statusSub = computed(() => {
    const d = selected.value;
    if (!d) return '';
    if (d.status === 'closed') return 'closed by a supervisor';
    if (d.isExpired) return 'past its end date';
    return 'taking comments';
});
const lastRespLine = computed(() => {
    const c = sortedComments.value[0];
    return c ? 'last ' + moment(c.createdAt).fromNow() : 'none yet';
});
const creatorInitials = computed(() => creatorName(selected.value).split(' ').map(w => w[0]).join('').slice(0, 2).toUpperCase());
const progressSteps = computed(() => {
    const d = selected.value;
    if (!d) return [];
    const routed = !!d.offices?.length;
    const responded = respTotal.value > 0;
    const finished = d.status === 'closed' || d.isExpired;
    return [
        { label: 'Opened', icon: 'bi-play-circle', state: 'done' },
        { label: 'Routed', icon: 'bi-diagram-3', state: routed ? 'done' : 'now' },
        { label: 'First comment', icon: 'bi-chat-dots', state: responded ? 'done' : (routed ? 'now' : '') },
        { label: d.isExpired && d.status === 'open' ? 'Expired' : 'Closed', icon: 'bi-lock', state: finished ? (d.isExpired && d.status === 'open' ? 'bad' : 'done') : '' },
    ];
});

// ---- manage: pick what to do, then do it
const manageType = ref(null);
const statusAction = computed(() => (selected.value?.status === 'open' && !selected.value?.isExpired ? 'close' : 'reopen'));
const MANAGE_META = {
    assign: { icon: 'bi-diagram-3', bg: '#EDE7F6', color: '#5E35B1', label: 'Assign offices', hint: 'Choose which offices handle it.' },
    close: { icon: 'bi-lock', bg: '#FBE6E8', color: '#B3121F', label: 'Close discussion', hint: 'Stop taking comments.' },
    reopen: { icon: 'bi-unlock', bg: '#E4F6EA', color: '#1C8A3B', label: 'Reopen discussion', hint: 'Take comments again.' },
};
const manageMeta = computed(() => MANAGE_META[manageType.value === 'status' ? statusAction.value : manageType.value] || null);
const manageTypes = computed(() => [
    { value: 'assign', ...MANAGE_META.assign },
    { value: 'status', ...MANAGE_META[statusAction.value] },
]);
const statusEffects = computed(() => (statusAction.value === 'close'
    ? [
        { icon: 'bi-lock', tone: 'red', title: 'It stops taking comments', text: 'Residents can still read it, but cannot add to it.' },
        { icon: 'bi-arrow-counterclockwise', tone: 'blue', title: 'You can reopen it', text: 'Reopening starts it again with no end date.' },
    ]
    : [
        { icon: 'bi-unlock', tone: 'teal', title: 'It takes comments again', text: selected.value?.isExpired ? 'Its end date has passed, so it reopens with no end date.' : 'Residents can add to it again.' },
        { icon: 'bi-clock-history', tone: 'amber', title: 'It counts as reopened', text: 'It is counted in the reopen rate on the overview.' },
    ]));

const openDetail = async (row) => {
    detailTab.value = 'overview';
    manageType.value = null;
    detailDialog.value = true;
    detailLoading.value = true;
    suggestions.value = [];
    suggestionsChecked.value = false;
    try {
        const response = await api.get(`/discussion/${row.id}`);
        selected.value = response.data.data;
        selectedOfficeIds.value = (selected.value.offices || []).map(o => o.id);
        reasonsByOffice.value = {};
    } catch (e) {
        console.error(e);
    } finally {
        detailLoading.value = false;
    }
};

// The line under "actions" in the detail dialog: what state this discussion is in and what closing or
// reopening does to it.
const actionsHint = computed(() => {
    const d = selected.value;
    if (!d) return '';
    if (d.status === 'closed') return 'Closed — it takes no new comments. Reopen it to take comments again.';
    if (d.isExpired) return 'Expired — it stopped taking comments on its expiry date. Reopen it to take comments again (it will have no expiry date).';
    return 'Open — citizens can add comments until it is closed or expires.';
});

const toggleStatus = async (action) => {
    const result = await Swal.fire({
        title: 'Confirm',
        html: action === 'close'
            ? 'Close this discussion? Citizens will no longer be able to add comments.'
            : (selected.value?.isExpired
                ? 'Reopen this discussion? Its expiry date has passed, so it will reopen with no expiry date and citizens will be able to add comments again.'
                : 'Reopen this discussion? Citizens will be able to add comments again.'),
        icon: 'warning',
        showCancelButton: true,
        confirmButtonText: 'confirm',
        cancelButtonText: 'cancel',
        reverseButtons: true
    });
    if (!result.isConfirmed) return;

    statusLoading.value = true;
    try {
        await api.post(`/discussion/${selected.value.id}/${action}`);
        await openDetail(selected.value);
        loadDiscussions();
    } catch (e) {
        console.error(e);
        Toast.fire({ icon: 'error', html: `<div class="text-caption">${e.response?.data?.message || 'Unable to update this discussion.'}</div>` });
    } finally {
        statusLoading.value = false;
    }
};

/* -------------------- comments -------------------- */

const commentContent = ref('');
const commentLoading = ref(false);

const submitComment = async () => {
    if (!selected.value?.id || !commentContent.value.trim()) return;
    commentLoading.value = true;
    try {
        await api.post(`/discussion/${selected.value.id}/comment`, { content: commentContent.value });
        commentContent.value = '';
        await openDetail(selected.value);
        loadDiscussions();
    } catch (e) {
        console.error(e);
        Toast.fire({ icon: 'error', html: `<div class="text-caption">${e.response?.data?.message || 'Unable to post this comment.'}</div>` });
    } finally {
        commentLoading.value = false;
    }
};

// the open dialog is kept current too, without sending it back to its first page or touching what is being typed
const reloadSelected = async () => {
    if (!detailDialog.value || !selected.value?.id) return;
    try {
        const response = await api.get(`/discussion/${selected.value.id}`);
        selected.value = response.data.data;
    } catch (e) {
        console.error(e);
    }
};

// anyone's change (a new one, a comment, closed, reopened, assigned) shows here without pressing refresh
useLiveRefresh(['discussion'], () => Promise.all([loadDiscussions({ quiet: true }), reloadSelected()]));

onMounted(() => {
    loadDiscussions();
    if (isSupervisor.value) loadOfficeOptions();
});
</script>

<style scoped>
.dp-shell {
    display: grid;
    grid-template-columns: 1fr 380px;
    gap: 16px;
    align-items: start;
}
@media (max-width: 1200px) {
    .dp-shell {
        grid-template-columns: 1fr;
    }
}
.dp-main {
    min-width: 0;
}
.dp-header {
    flex-wrap: wrap;
    gap: 8px;
}
.dp-eyebrow {
    font-size: 11px;
    letter-spacing: .06em;
    text-transform: uppercase;
    color: #8493AC;
    margin-bottom: 2px;
}
.dp-year-group {
    display: inline-flex;
    align-items: center;
    background: #F6F9FC;
    border: 1px solid #DCE4F0;
    border-radius: 8px;
    padding: 2px 4px;
    gap: 2px;
}
.dp-year-value {
    min-width: 44px;
    text-align: center;
    font-size: 13px;
    font-weight: 600;
    font-variant-numeric: tabular-nums;
    color: #16233A;
}
.dp-period-group {
    display: inline-flex;
    background: #F6F9FC;
    border: 1px solid #DCE4F0;
    border-radius: 8px;
    padding: 2px;
    gap: 2px;
}
.dp-period-btn {
    background: transparent;
    color: #4C5C79;
    min-height: 26px;
    padding: 0 12px;
    border-radius: 4px;
}
.dp-period-btn--active {
    background: var(--q-primary);
    color: #FFFFFF;
}
.dp-kpi-grid {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(140px, 1fr));
    gap: 8px;
}
.dp-kpi {
    width: 100%;
    height: 100%;
    min-height: 92px;
    padding: 14px 12px;
    box-sizing: border-box;
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    text-align: center;
}
.dp-kpi-value {
    font-size: 26px;
    font-weight: 700;
    line-height: 1.15;
    font-variant-numeric: tabular-nums;
}
.dp-kpi-label {
    font-size: 11px;
    letter-spacing: .02em;
    text-transform: uppercase;
    margin-top: 4px;
}
.dp-panel-grid {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
    gap: 12px;
}
.dp-panel {
    min-width: 0;
}
.dp-rail {
    min-width: 0;
}
.dp-rail-card {
    display: flex;
    flex-direction: column;
    max-height: 80vh;
    position: relative;
}
.dp-back-to-top {
    position: absolute;
    bottom: 16px;
    right: 16px;
    z-index: 2;
    box-shadow: 0 2px 8px rgba(0, 0, 0, 0.25);
}
@media (min-width: 1201px) {
    .dp-rail-card {
        position: fixed;
        top: 0;
        right: 0;
        bottom: 0;
        width: 380px;
        max-height: none;
        border-radius: 0;
        border-left: 1px solid #DCE4F0;
    }
}
.dp-rail-head {
    padding: 16px;
    flex-shrink: 0;
}
.dp-search :deep(.q-field__control) {
    border-radius: 4px;
    background: #F6F9FC;
}
.dp-rail-list {
    overflow-y: auto;
    flex: 1;
    min-height: 200px;
}
.dp-list-item {
    padding: 10px 16px;
    border-bottom: 1px solid rgba(0, 0, 0, 0.06);
    border-left: 3px solid transparent;
    cursor: pointer;
}
.dp-list-item:hover {
    background: #F6F9FC;
}
.dp-list-item.sev-good {
    border-left-color: var(--q-positive);
}
.dp-list-item.sev-warn {
    border-left-color: var(--q-warning);
}
.dp-list-item.sev-flat {
    border-left-color: #E0E0E0;
}
.dp-list-empty {
    padding: 32px 16px;
    text-align: center;
    color: #9E9E9E;
}
.dp-pill {
    font-size: 10.5px;
    font-weight: 600;
    letter-spacing: .02em;
    text-transform: uppercase;
    padding: 2px 8px;
    border-radius: 100px;
}
.dp-pill--office {
    background: #F6F9FC;
    color: #4C5C79;
}
.dp-pill--warn {
    background: #FDECEE;
    color: #C10015;
}
.dp-title {
    display: -webkit-box;
    -webkit-line-clamp: 2;
    -webkit-box-orient: vertical;
    overflow: hidden;
    line-height: 1.35;
    text-transform: capitalize;
}
.dp-ends {
    margin-left: auto;
    font-size: 11px;
}
.dp-chip {
    background: #FFFFFF;
    color: #4C5C79;
    border: 1px solid #DCE4F0;
    min-height: 26px;
    padding: 0 12px;
    font-size: 12px;
}
.dp-chip--active {
    background: var(--q-primary);
    color: #FFFFFF;
    border-color: var(--q-primary);
}
.dp-comment-list {
    max-height: 420px;
    overflow-y: auto;
}
</style>
