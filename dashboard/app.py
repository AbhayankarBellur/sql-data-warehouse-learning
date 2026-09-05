"""
app.py
------
Sales Performance Dashboard — powered by the Gold star schema.

Architecture:
    PostgreSQL (Gold layer)
        → database.py  (connection)
        → queries.py   (aggregations)
        → app.py       (presentation)

Only gold.fact_sales, gold.dim_customers, gold.dim_products are consumed.
"""

import plotly.express as px
import plotly.graph_objects as go
import streamlit as st

from queries import (
    get_category_performance,
    get_country_performance,
    get_kpis,
    get_monthly_trend,
    get_top_products,
    get_yearly_performance,
)

# ── Page config ──────────────────────────────────────────────────────────────

st.set_page_config(
    page_title="Sales Performance Dashboard",
    page_icon="📊",
    layout="wide",
)

# ── Custom CSS — tighten metric cards ────────────────────────────────────────

st.markdown(
    """
    <style>
        [data-testid="metric-container"] {
            background-color: #1e1e2e;
            border: 1px solid #313244;
            border-radius: 8px;
            padding: 16px 20px;
        }
        [data-testid="stMetricLabel"]  { color: #a6adc8; font-size: 13px; }
        [data-testid="stMetricValue"]  { color: #cdd6f4; font-size: 26px; }
        [data-testid="stMetricDelta"]  { color: #a6e3a1; }
        .section-header {
            font-size: 15px;
            font-weight: 600;
            color: #89b4fa;
            text-transform: uppercase;
            letter-spacing: 0.08em;
            margin-bottom: 4px;
        }
    </style>
    """,
    unsafe_allow_html=True,
)

PLOTLY_TEMPLATE = "plotly_dark"
ACCENT          = "#89b4fa"   # blue
ACCENT2         = "#a6e3a1"   # green
ACCENT3         = "#fab387"   # peach


def fmt_currency(value) -> str:
    if value >= 1_000_000:
        return f"${value/1_000_000:.2f}M"
    if value >= 1_000:
        return f"${value/1_000:.1f}K"
    return f"${value:,.0f}"


# ── Load data (cached so reruns are instant) ─────────────────────────────────

@st.cache_data(ttl=300)
def load_all():
    return {
        "kpis":       get_kpis(),
        "monthly":    get_monthly_trend(),
        "yearly":     get_yearly_performance(),
        "categories": get_category_performance(),
        "countries":  get_country_performance(),
        "products":   get_top_products(limit=10),
    }


data = load_all()
kpis = data["kpis"].iloc[0]


# ── Header ───────────────────────────────────────────────────────────────────

st.title("📊 Sales Performance Dashboard")
st.caption("Source: PostgreSQL · Gold layer · 2011 – 2013 (full years)")
st.divider()


# ── 1. KPI Cards ─────────────────────────────────────────────────────────────

st.markdown('<p class="section-header">Executive Overview</p>', unsafe_allow_html=True)

c1, c2, c3, c4, c5, c6 = st.columns(6)

c1.metric("Total Revenue",    fmt_currency(float(kpis["total_revenue"])))
c2.metric("Total Profit",     fmt_currency(float(kpis["total_profit"])))
c3.metric("Profit Margin",    f"{float(kpis['profit_margin_pct']):.1f}%")
c4.metric("Total Orders",     f"{int(kpis['total_orders']):,}")
c5.metric("Avg Order Value",  fmt_currency(float(kpis["avg_order_value"])))
c6.metric("Total Customers",  f"{int(kpis['total_customers']):,}")

st.divider()


# ── 2. Monthly Revenue & Profit Trend ────────────────────────────────────────

st.markdown('<p class="section-header">Revenue & Profit Over Time (Monthly)</p>', unsafe_allow_html=True)

monthly = data["monthly"].copy()
monthly["order_month"] = monthly["order_month"].astype(str)
monthly["profit"] = monthly["profit"].astype(float)

fig_trend = go.Figure()
fig_trend.add_trace(go.Scatter(
    x=monthly["order_month"], y=monthly["revenue"],
    name="Revenue", mode="lines+markers",
    line=dict(color=ACCENT, width=2),
    marker=dict(size=4),
))
fig_trend.add_trace(go.Scatter(
    x=monthly["order_month"], y=monthly["profit"],
    name="Profit", mode="lines+markers",
    line=dict(color=ACCENT2, width=2, dash="dot"),
    marker=dict(size=4),
))
fig_trend.update_layout(
    template=PLOTLY_TEMPLATE,
    height=320,
    margin=dict(t=10, b=40, l=10, r=10),
    legend=dict(orientation="h", yanchor="bottom", y=1.02, xanchor="left", x=0),
    xaxis_title=None,
    yaxis_tickprefix="$",
    yaxis_tickformat=",",
)
st.plotly_chart(fig_trend, use_container_width=True)

st.divider()


# ── 3. Category + Country (side by side) ─────────────────────────────────────

col_left, col_right = st.columns(2)

# Category revenue bar
with col_left:
    st.markdown('<p class="section-header">Revenue by Category</p>', unsafe_allow_html=True)
    cats = data["categories"].copy()
    cats["profit"] = cats["profit"].astype(float)

    fig_cat_rev = px.bar(
        cats,
        x="revenue", y="category",
        orientation="h",
        color="profit_margin_pct",
        color_continuous_scale=["#313244", ACCENT2],
        labels={"revenue": "Revenue ($)", "category": "", "profit_margin_pct": "Margin %"},
        template=PLOTLY_TEMPLATE,
        text=cats["revenue"].apply(fmt_currency),
    )
    fig_cat_rev.update_traces(textposition="outside")
    fig_cat_rev.update_layout(
        height=260,
        margin=dict(t=10, b=10, l=10, r=10),
        coloraxis_colorbar=dict(title="Margin %", thickness=12),
        xaxis_tickprefix="$", xaxis_tickformat=",",
    )
    st.plotly_chart(fig_cat_rev, use_container_width=True)

# Country revenue bar
with col_right:
    st.markdown('<p class="section-header">Revenue by Country</p>', unsafe_allow_html=True)
    countries = data["countries"].copy()
    countries["profit"] = countries["profit"].astype(float)

    fig_country = px.bar(
        countries,
        x="revenue", y="country",
        orientation="h",
        color="revenue",
        color_continuous_scale=["#313244", ACCENT],
        labels={"revenue": "Revenue ($)", "country": ""},
        template=PLOTLY_TEMPLATE,
        text=countries["revenue"].apply(fmt_currency),
    )
    fig_country.update_traces(textposition="outside")
    fig_country.update_layout(
        height=260,
        margin=dict(t=10, b=10, l=10, r=10),
        coloraxis_showscale=False,
        xaxis_tickprefix="$", xaxis_tickformat=",",
    )
    st.plotly_chart(fig_country, use_container_width=True)

st.divider()


# ── 4. Category Margin + Yearly Performance (side by side) ───────────────────

col_margin, col_yearly = st.columns(2)

# Margin donut
with col_margin:
    st.markdown('<p class="section-header">Profit Margin by Category</p>', unsafe_allow_html=True)
    cats_margin = data["categories"].copy()
    cats_margin["profit"] = cats_margin["profit"].astype(float)

    fig_margin = px.bar(
        cats_margin,
        x="category", y="profit_margin_pct",
        color="category",
        color_discrete_sequence=[ACCENT, ACCENT2, ACCENT3],
        labels={"profit_margin_pct": "Margin (%)", "category": ""},
        template=PLOTLY_TEMPLATE,
        text=cats_margin["profit_margin_pct"].apply(lambda v: f"{v:.1f}%"),
    )
    fig_margin.update_traces(textposition="outside")
    fig_margin.update_layout(
        height=280,
        margin=dict(t=10, b=10, l=10, r=10),
        showlegend=False,
        yaxis_ticksuffix="%",
        yaxis_range=[0, 80],
    )
    st.plotly_chart(fig_margin, use_container_width=True)

# Yearly grouped bar
with col_yearly:
    st.markdown('<p class="section-header">Yearly Revenue vs Profit</p>', unsafe_allow_html=True)
    yearly = data["yearly"].copy()
    yearly["profit"] = yearly["profit"].astype(float)

    fig_yearly = go.Figure()
    fig_yearly.add_trace(go.Bar(
        x=yearly["order_year"].astype(str), y=yearly["revenue"],
        name="Revenue", marker_color=ACCENT,
    ))
    fig_yearly.add_trace(go.Bar(
        x=yearly["order_year"].astype(str), y=yearly["profit"],
        name="Profit", marker_color=ACCENT2,
    ))
    fig_yearly.update_layout(
        barmode="group",
        template=PLOTLY_TEMPLATE,
        height=280,
        margin=dict(t=10, b=10, l=10, r=10),
        legend=dict(orientation="h", yanchor="bottom", y=1.02),
        xaxis_title=None,
        yaxis_tickprefix="$", yaxis_tickformat=",",
    )
    st.plotly_chart(fig_yearly, use_container_width=True)

st.divider()


# ── 5. Top 10 Products table ──────────────────────────────────────────────────

st.markdown('<p class="section-header">Top 10 Products by Revenue</p>', unsafe_allow_html=True)

products = data["products"].copy()
products["profit"] = products["profit"].astype(float)
products["revenue_fmt"]  = products["revenue"].apply(fmt_currency)
products["profit_fmt"]   = products["profit"].apply(fmt_currency)
products["margin_fmt"]   = products["profit_margin_pct"].apply(lambda v: f"{v:.1f}%")

st.dataframe(
    products[[
        "product_name", "category", "subcategory",
        "revenue_fmt", "profit_fmt", "margin_fmt", "quantity_sold",
    ]].rename(columns={
        "product_name": "Product",
        "category":     "Category",
        "subcategory":  "Subcategory",
        "revenue_fmt":  "Revenue",
        "profit_fmt":   "Profit",
        "margin_fmt":   "Margin",
        "quantity_sold":"Units Sold",
    }),
    use_container_width=True,
    hide_index=True,
)

st.divider()
st.caption("Built with PostgreSQL · dbt-style Bronze→Silver→Gold pipeline · Streamlit + Plotly")
