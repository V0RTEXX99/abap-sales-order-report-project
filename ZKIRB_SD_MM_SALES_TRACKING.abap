*&---------------------------------------------------------------------*
*& Program     : ZKIRB_SD_MM_SALES_TRACKING
*& Title       : Sales Order Tracking & Material Status Report
*& Author      : KIIT SAP Project Team
*& Date        : 2025
*& Description : Custom ALV Report for SD and MM functional areas.
*&               Joins VBAK, VBAP, and MAKT to display Sales Order
*&               details along with Material Descriptions. Uses the
*&               REUSE_ALV_GRID_DISPLAY function module for output.
*&
*& Compatible  : SAP ECC 6.0 and SAP S/4HANA (any release)
*& Transaction : Can be assigned to a custom Z-transaction via SE93
*&
*& ---------------------------------------------------------------
*& CUSTOMIZATION GUIDE (For Project Report Reference)
*& ---------------------------------------------------------------
*& STEP 1 - DATA DECLARATION  : All global data objects are declared
*&          in the section below. Tables use prefix GT_, structures
*&          use prefix GS_, constants use prefix GC_, and work areas
*&          for field catalog/layout use prefix GS_FCAT / GS_LAYOUT.
*&
*& STEP 2 - SELECTION SCREEN  : Three SELECT-OPTIONS are provided for
*&          user-defined filtering. Extend by adding more PARAMETERS
*&          or SELECT-OPTIONS blocks as required by business rules.
*&
*& STEP 3 - DATA RETRIEVAL    : Data is fetched using a primary SELECT
*&          on VBAK+VBAP via INNER JOIN, and MAKT descriptions are
*&          fetched separately using FOR ALL ENTRIES for performance
*&          safety. Language filtering uses SY-LANGU automatically.
*&
*& STEP 4 - ALV CONFIGURATION : Field catalog is built manually via
*&          PERFORM routines. ALV layout settings (zebra, column
*&          optimization) are applied in GS_LAYOUT structure before
*&          calling REUSE_ALV_GRID_DISPLAY.
*&
*& STEP 5 - OUTPUT             : TOP-OF-PAGE event fires the custom
*&          header subroutine. Click events and hotspot navigation
*&          can be added via the I_CALLBACK_USER_COMMAND parameter.
*& ---------------------------------------------------------------
*&---------------------------------------------------------------------*

REPORT zkirb_sd_mm_sales_tracking
  LINE-SIZE  250
  LINE-COUNT 65
  NO STANDARD PAGE HEADING
  MESSAGE-ID 00.

*&---------------------------------------------------------------------*
*& STEP 1: GLOBAL DATA DECLARATIONS
*& Naming Conventions:
*&   GT_  = Global Internal Table
*&   GS_  = Global Structure (Work Area)
*&   GC_  = Global Constant
*&   GV_  = Global Variable
*&   GT_FCAT = Field Catalog Table for ALV
*&   GS_LAYOUT = ALV Layout Structure
*&---------------------------------------------------------------------*

* --- Type Pool for ALV (Required for REUSE_ALV_GRID_DISPLAY) ---
TYPE-POOLS: slis.

*-----------------------------------------------------------------------
* Local structure definition: combines fields from VBAK, VBAP, MAKT
* This single flat structure is what the ALV grid will display.
*-----------------------------------------------------------------------
TYPES: BEGIN OF ty_sales_order_report,
         vbeln TYPE vbak-vbeln,    "Sales Document Number
         erdat TYPE vbak-erdat,    "Document Creation Date
         auart TYPE vbak-auart,    "Sales Document Type
         kunnr TYPE vbak-kunnr,    "Sold-to Party (Customer)
         posnr TYPE vbap-posnr,    "Sales Document Item Number
         matnr TYPE vbap-matnr,    "Material Number
         arktx TYPE vbap-arktx,    "Short Text (Item Level)
         kwmeng TYPE vbap-kwmeng,  "Cumulative Order Quantity
         vrkme TYPE vbap-vrkme,    "Sales Unit of Measure
         netpr TYPE vbap-netpr,    "Net Price
         waerk TYPE vbak-waerk,    "Document Currency
         maktx TYPE makt-maktx,    "Material Description (from MAKT)
       END OF ty_sales_order_report.

* --- Global Internal Table for ALV Output ---
DATA: gt_sales_report  TYPE STANDARD TABLE OF ty_sales_order_report,
      gs_sales_report  TYPE ty_sales_order_report.

* --- Global Internal Table for MAKT (Material Descriptions) ---
DATA: gt_makt          TYPE STANDARD TABLE OF makt,
      gs_makt          TYPE makt.

* --- Temporary table for VBAK + VBAP JOIN result ---
TYPES: BEGIN OF ty_vbak_vbap,
         vbeln  TYPE vbak-vbeln,
         erdat  TYPE vbak-erdat,
         auart  TYPE vbak-auart,
         kunnr  TYPE vbak-kunnr,
         waerk  TYPE vbak-waerk,
         posnr  TYPE vbap-posnr,
         matnr  TYPE vbap-matnr,
         arktx  TYPE vbap-arktx,
         kwmeng TYPE vbap-kwmeng,
         vrkme  TYPE vbap-vrkme,
         netpr  TYPE vbap-netpr,
       END OF ty_vbak_vbap.

DATA: gt_vbak_vbap     TYPE STANDARD TABLE OF ty_vbak_vbap,
      gs_vbak_vbap     TYPE ty_vbak_vbap.

* --- ALV Field Catalog and Layout ---
DATA: gt_fcat          TYPE slis_t_fieldcat_alv,   "Field catalog table
      gs_fcat          TYPE slis_fieldcat_alv,      "Field catalog work area
      gs_layout        TYPE slis_layout_alv.        "ALV layout settings

* --- ALV Program-Level Settings ---
DATA: gv_repid         TYPE sy-repid,               "Current Program Name
      gv_lines         TYPE i.                       "Number of output rows

* --- Global Constant: Report Title ---
DATA: gc_report_title  TYPE string
        VALUE 'KIIT SAP PROJECT | Sales Order Tracking & Material Status Report'.

*&---------------------------------------------------------------------*
*& STEP 2: SELECTION SCREEN DEFINITION
*& SELECT-OPTIONS create ranges (low, high, sign, option) for filtering.
*& PARAMETERS create single-value input fields.
*&
*& CUSTOMIZATION: Add or remove SELECT-OPTIONS below to match your
*& business requirement. Use MODIF ID to group fields for visibility.
*&---------------------------------------------------------------------*

SELECTION-SCREEN BEGIN OF BLOCK blk_header WITH FRAME TITLE TEXT-001.

  * --- Sales Document Number Range (VBAK-VBELN) ---
  SELECT-OPTIONS: so_vbeln FOR vbak-vbeln
                  MATCHCODE OBJECT DEBI
                  NO INTERVALS.          "Remove NO INTERVALS to allow ranges

  * --- Document Created-On Date Range (VBAK-ERDAT) ---
  SELECT-OPTIONS: so_erdat FOR vbak-erdat.

  * --- Material Number Range (VBAP-MATNR) ---
  SELECT-OPTIONS: so_matnr FOR vbap-matnr
                  MATCHCODE OBJECT MAT1.

SELECTION-SCREEN END OF BLOCK blk_header.

SELECTION-SCREEN BEGIN OF BLOCK blk_options WITH FRAME TITLE TEXT-002.

  * --- Sales Document Type (Optional Single Value Filter) ---
  PARAMETERS: p_auart TYPE vbak-auart DEFAULT 'OR'.

  * --- Customer Number (Optional) ---
  PARAMETERS: p_kunnr TYPE vbak-kunnr MATCHCODE OBJECT DEBI.

SELECTION-SCREEN END OF BLOCK blk_options.

*&---------------------------------------------------------------------*
*& INITIALIZATION EVENT
*& Sets default values and initializes global variables before the
*& selection screen is displayed to the user.
*&---------------------------------------------------------------------*

INITIALIZATION.

  * Assign current program name for ALV callback
  gv_repid = sy-repid.

  * Default text for selection screen block titles (normally in Text Symbols)
  * In SE38, create Text Symbols 001 and 002 for localized labels.
  " TEXT-001 = 'Sales Order Selection Criteria'
  " TEXT-002 = 'Additional Filter Options'

*&---------------------------------------------------------------------*
*& AT SELECTION-SCREEN EVENT
*& Perform input validation before the main logic executes.
*& CUSTOMIZATION: Add field-level validation here.
*&---------------------------------------------------------------------*

AT SELECTION-SCREEN.

  * Validate that at least one filter criterion is filled
  IF so_vbeln IS INITIAL
    AND so_erdat IS INITIAL
    AND so_matnr IS INITIAL
    AND p_kunnr  IS INITIAL.

    MESSAGE 'Please enter at least one selection criterion.' TYPE 'W'.

  ENDIF.

*&---------------------------------------------------------------------*
*& START-OF-SELECTION EVENT (MAIN PROCESSING BLOCK)
*& This is the primary data retrieval and processing section.
*& The sequence is:
*&   1. Fetch data from VBAK and VBAP using INNER JOIN
*&   2. Fetch MAKT descriptions using FOR ALL ENTRIES
*&   3. Merge datasets into the final output table GT_SALES_REPORT
*&   4. Build the ALV Field Catalog
*&   5. Configure the ALV Layout
*&   6. Call REUSE_ALV_GRID_DISPLAY for output
*&---------------------------------------------------------------------*

START-OF-SELECTION.

  "Step A: Fetch Sales Order Header + Item data via INNER JOIN
  PERFORM fetch_sales_order_data.

  "Step B: Proceed only if data was retrieved
  IF gt_vbak_vbap IS INITIAL.
    MESSAGE 'No records found for the given selection criteria.' TYPE 'S'
            DISPLAY LIKE 'W'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  "Step C: Fetch Material Descriptions from MAKT using FOR ALL ENTRIES
  PERFORM fetch_material_descriptions.

  "Step D: Build the final merged output table
  PERFORM build_output_table.

  "Step E: Build ALV Field Catalog manually
  PERFORM build_field_catalog.

  "Step F: Configure ALV Grid Layout Settings
  PERFORM configure_alv_layout.

  "Step G: Display ALV Grid Output
  PERFORM display_alv_grid.

*&---------------------------------------------------------------------*
*& TOP-OF-PAGE EVENT
*& Fires at the top of each page in list-based output.
*& For ALV Grid display, the equivalent is the TOP-OF-LIST callback.
*& This subroutine is called via the I_CALLBACK_TOP_OF_PAGE parameter.
*&---------------------------------------------------------------------*

TOP-OF-PAGE.

  PERFORM print_report_header.

*&---------------------------------------------------------------------*
*&      Form: FETCH_SALES_ORDER_DATA
*& Description: Retrieves Sales Order Header (VBAK) and Item (VBAP)
*&              data using an INNER JOIN on the primary key VBELN.
*&              SELECT-OPTIONS are applied using the IN operator, which
*&              automatically handles ranges, single values, and
*&              exclusions as maintained on the selection screen.
*&
*& CUSTOMIZATION: Add additional fields from VBAK or VBAP to the
*&              ty_vbak_vbap type definition and expand the SELECT
*&              field list accordingly.
*&---------------------------------------------------------------------*

FORM fetch_sales_order_data.

  * Clear the work table before fetching
  CLEAR gt_vbak_vbap.
  REFRESH gt_vbak_vbap.

  * ---------------------------------------------------------------
  * INNER JOIN between VBAK (Sales Order Header) and VBAP (Sales
  * Order Items). The join condition is the document number VBELN.
  * WHERE clause applies the selection screen filters using IN.
  * ---------------------------------------------------------------
  SELECT
      vbak~vbeln                 "Sales Document
      vbak~erdat                 "Created On
      vbak~auart                 "Document Type
      vbak~kunnr                 "Customer Number
      vbak~waerk                 "Currency Key
      vbap~posnr                 "Item Number
      vbap~matnr                 "Material Number
      vbap~arktx                 "Item Short Text
      vbap~kwmeng                "Order Quantity
      vbap~vrkme                 "Sales Unit
      vbap~netpr                 "Net Price
    INTO TABLE gt_vbak_vbap
    FROM vbak
      INNER JOIN vbap
        ON vbak~vbeln = vbap~vbeln
   WHERE vbak~vbeln IN so_vbeln   "Sales Document Filter
     AND vbak~erdat IN so_erdat   "Date Created Filter
     AND vbap~matnr IN so_matnr   "Material Number Filter
     AND vbak~auart =  p_auart    "Sales Document Type Filter
     AND ( p_kunnr IS INITIAL OR vbak~kunnr = p_kunnr ) "Customer Filter
     AND vbap~matnr <> space.     "Exclude items with no material number

  * Count retrieved rows
  gv_lines = sy-dbcnt.

  IF sy-subrc <> 0.
    CLEAR gt_vbak_vbap.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form: FETCH_MATERIAL_DESCRIPTIONS
*& Description: Retrieves material descriptions from MAKT table.
*&              Uses FOR ALL ENTRIES based on the material numbers
*&              already present in GT_VBAK_VBAP for efficiency.
*&
*&              Key design: MAKT-SPRAS = SY-LANGU ensures descriptions
*&              are returned in the current user's logon language.
*&
*& CUSTOMIZATION: To support additional languages, change SY-LANGU to
*&              a parameter or extend with a COLLECT approach.
*&---------------------------------------------------------------------*

FORM fetch_material_descriptions.

  * Clear the material description table
  CLEAR gt_makt.
  REFRESH gt_makt.

  * Safety check: FOR ALL ENTRIES must not be run on an empty driver table
  IF gt_vbak_vbap IS INITIAL.
    RETURN.
  ENDIF.

  * ---------------------------------------------------------------
  * FOR ALL ENTRIES: Selects MAKT rows only for the material numbers
  * that exist in the driver table GT_VBAK_VBAP. This avoids a full
  * table scan and is more efficient than a subquery for this pattern.
  *
  * IMPORTANT: SPRAS = SY-LANGU ensures language-specific descriptions
  * are fetched (e.g., EN for English, DE for German, etc.)
  * ---------------------------------------------------------------
  SELECT matnr
         spras
         maktx                   "Material Description (medium length)
         makts                   "Material Description (short)
    INTO TABLE gt_makt
    FROM makt
    FOR ALL ENTRIES IN gt_vbak_vbap
   WHERE matnr = gt_vbak_vbap-matnr
     AND spras = sy-langu.       "Filter by current system logon language

  IF sy-subrc <> 0.
    CLEAR gt_makt.
  ENDIF.

  * Sort for binary search access in the merge step
  SORT gt_makt BY matnr.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form: BUILD_OUTPUT_TABLE
*& Description: Merges the VBAK+VBAP data with MAKT descriptions into
*&              the final output internal table GT_SALES_REPORT.
*&              Uses READ TABLE with BINARY SEARCH for O(log n) lookup.
*&
*& CUSTOMIZATION: Apply any additional business logic here, such as
*&              traffic-light coding, currency conversion, or appending
*&              calculated fields before the data reaches the ALV.
*&---------------------------------------------------------------------*

FORM build_output_table.

  * Clear and initialize the output table
  CLEAR gt_sales_report.
  REFRESH gt_sales_report.

  * Loop over each Sales Order line and map to report structure
  LOOP AT gt_vbak_vbap INTO gs_vbak_vbap.

    * Initialize the output work area cleanly
    CLEAR gs_sales_report.

    * --- Map VBAK fields ---
    gs_sales_report-vbeln  = gs_vbak_vbap-vbeln.
    gs_sales_report-erdat  = gs_vbak_vbap-erdat.
    gs_sales_report-auart  = gs_vbak_vbap-auart.
    gs_sales_report-kunnr  = gs_vbak_vbap-kunnr.
    gs_sales_report-waerk  = gs_vbak_vbap-waerk.

    * --- Map VBAP fields ---
    gs_sales_report-posnr  = gs_vbak_vbap-posnr.
    gs_sales_report-matnr  = gs_vbak_vbap-matnr.
    gs_sales_report-arktx  = gs_vbak_vbap-arktx.
    gs_sales_report-kwmeng = gs_vbak_vbap-kwmeng.
    gs_sales_report-vrkme  = gs_vbak_vbap-vrkme.
    gs_sales_report-netpr  = gs_vbak_vbap-netpr.

    * --- Lookup MAKT description using BINARY SEARCH ---
    READ TABLE gt_makt INTO gs_makt
         WITH KEY matnr = gs_vbak_vbap-matnr
         BINARY SEARCH.

    IF sy-subrc = 0.
      gs_sales_report-maktx = gs_makt-maktx.   "Assign material description
    ELSE.
      * If no description found (e.g., missing language entry), use item text
      gs_sales_report-maktx = gs_vbak_vbap-arktx.
    ENDIF.

    * Append the populated work area to the output table
    APPEND gs_sales_report TO gt_sales_report.

  ENDLOOP.

  * Sort the output by Sales Document and Item Number for clean display
  SORT gt_sales_report BY vbeln ASCENDING
                          posnr ASCENDING.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form: BUILD_FIELD_CATALOG
*& Description: Manually constructs the ALV Field Catalog (GT_FCAT).
*&              Each column in the ALV output requires one GS_FCAT entry
*&              specifying its source field, table, column position,
*&              header text, and optional display properties.
*&
*& CUSTOMIZATION: To add or remove columns, copy or delete a field
*&              catalog block. Adjust COL_POS for the column order.
*&              Use KEY = 'X' to make a column a primary key column
*&              (displayed in bold/locked). Use NO_OUT = 'X' to
*&              initially hide a column (still accessible via variants).
*&---------------------------------------------------------------------*

FORM build_field_catalog.

  CLEAR gt_fcat.
  REFRESH gt_fcat.

  * ---------------------------------------------------------------
  * Column 1: Sales Document Number (VBELN)
  * Marked as KEY so it appears highlighted in the ALV grid.
  * HOTSPOT allows click-navigation to VA03 if callback is wired.
  * ---------------------------------------------------------------
  CLEAR gs_fcat.
  gs_fcat-col_pos    = 1.
  gs_fcat-fieldname  = 'VBELN'.
  gs_fcat-tabname    = 'GT_SALES_REPORT'.
  gs_fcat-seltext_m  = 'Sales Doc.'.
  gs_fcat-seltext_l  = 'Sales Document'.
  gs_fcat-key        = 'X'.           "Mark as key column (bold display)
  gs_fcat-hotspot    = 'X'.           "Enable hotspot for click navigation
  gs_fcat-outputlen  = 12.
  APPEND gs_fcat TO gt_fcat.

  * ---------------------------------------------------------------
  * Column 2: Document Creation Date (ERDAT)
  * ---------------------------------------------------------------
  CLEAR gs_fcat.
  gs_fcat-col_pos    = 2.
  gs_fcat-fieldname  = 'ERDAT'.
  gs_fcat-tabname    = 'GT_SALES_REPORT'.
  gs_fcat-seltext_m  = 'Created On'.
  gs_fcat-seltext_l  = 'Document Created On'.
  gs_fcat-outputlen  = 10.
  APPEND gs_fcat TO gt_fcat.

  * ---------------------------------------------------------------
  * Column 3: Sales Document Type (AUART)
  * ---------------------------------------------------------------
  CLEAR gs_fcat.
  gs_fcat-col_pos    = 3.
  gs_fcat-fieldname  = 'AUART'.
  gs_fcat-tabname    = 'GT_SALES_REPORT'.
  gs_fcat-seltext_m  = 'Doc. Type'.
  gs_fcat-seltext_l  = 'Sales Document Type'.
  gs_fcat-outputlen  = 8.
  APPEND gs_fcat TO gt_fcat.

  * ---------------------------------------------------------------
  * Column 4: Customer Number (KUNNR)
  * ---------------------------------------------------------------
  CLEAR gs_fcat.
  gs_fcat-col_pos    = 4.
  gs_fcat-fieldname  = 'KUNNR'.
  gs_fcat-tabname    = 'GT_SALES_REPORT'.
  gs_fcat-seltext_m  = 'Customer'.
  gs_fcat-seltext_l  = 'Sold-to Party'.
  gs_fcat-outputlen  = 10.
  APPEND gs_fcat TO gt_fcat.

  * ---------------------------------------------------------------
  * Column 5: Sales Document Item Number (POSNR)
  * ---------------------------------------------------------------
  CLEAR gs_fcat.
  gs_fcat-col_pos    = 5.
  gs_fcat-fieldname  = 'POSNR'.
  gs_fcat-tabname    = 'GT_SALES_REPORT'.
  gs_fcat-seltext_m  = 'Item No.'.
  gs_fcat-seltext_l  = 'Sales Document Item'.
  gs_fcat-outputlen  = 8.
  APPEND gs_fcat TO gt_fcat.

  * ---------------------------------------------------------------
  * Column 6: Material Number (MATNR)
  * ---------------------------------------------------------------
  CLEAR gs_fcat.
  gs_fcat-col_pos    = 6.
  gs_fcat-fieldname  = 'MATNR'.
  gs_fcat-tabname    = 'GT_SALES_REPORT'.
  gs_fcat-seltext_m  = 'Material'.
  gs_fcat-seltext_l  = 'Material Number'.
  gs_fcat-outputlen  = 18.
  APPEND gs_fcat TO gt_fcat.

  * ---------------------------------------------------------------
  * Column 7: Material Description from MAKT (MAKTX)
  * This field comes from the MAKT table, language-filtered by SY-LANGU.
  * ---------------------------------------------------------------
  CLEAR gs_fcat.
  gs_fcat-col_pos    = 7.
  gs_fcat-fieldname  = 'MAKTX'.
  gs_fcat-tabname    = 'GT_SALES_REPORT'.
  gs_fcat-seltext_m  = 'Material Desc.'.
  gs_fcat-seltext_l  = 'Material Description'.
  gs_fcat-outputlen  = 40.
  APPEND gs_fcat TO gt_fcat.

  * ---------------------------------------------------------------
  * Column 8: Item Short Text (ARKTX) - from VBAP
  * Initially hidden - accessible via ALV variant settings
  * ---------------------------------------------------------------
  CLEAR gs_fcat.
  gs_fcat-col_pos    = 8.
  gs_fcat-fieldname  = 'ARKTX'.
  gs_fcat-tabname    = 'GT_SALES_REPORT'.
  gs_fcat-seltext_m  = 'Item Text'.
  gs_fcat-seltext_l  = 'Sales Item Short Text'.
  gs_fcat-outputlen  = 30.
  gs_fcat-no_out     = 'X'.           "Hidden by default; user can unhide
  APPEND gs_fcat TO gt_fcat.

  * ---------------------------------------------------------------
  * Column 9: Cumulative Order Quantity (KWMENG)
  * QFIELDNAME provides the unit of measure for automatic formatting.
  * ---------------------------------------------------------------
  CLEAR gs_fcat.
  gs_fcat-col_pos    = 9.
  gs_fcat-fieldname  = 'KWMENG'.
  gs_fcat-tabname    = 'GT_SALES_REPORT'.
  gs_fcat-seltext_m  = 'Quantity'.
  gs_fcat-seltext_l  = 'Order Quantity'.
  gs_fcat-outputlen  = 13.
  gs_fcat-datatype   = 'QUAN'.
  gs_fcat-qfieldname = 'VRKME'.       "Points to unit of measure field
  gs_fcat-do_sum     = 'X'.           "Enable totals row for quantity
  APPEND gs_fcat TO gt_fcat.

  * ---------------------------------------------------------------
  * Column 10: Sales Unit of Measure (VRKME)
  * Linked to KWMENG as its unit field.
  * ---------------------------------------------------------------
  CLEAR gs_fcat.
  gs_fcat-col_pos    = 10.
  gs_fcat-fieldname  = 'VRKME'.
  gs_fcat-tabname    = 'GT_SALES_REPORT'.
  gs_fcat-seltext_m  = 'Unit'.
  gs_fcat-seltext_l  = 'Sales Unit'.
  gs_fcat-outputlen  = 5.
  APPEND gs_fcat TO gt_fcat.

  * ---------------------------------------------------------------
  * Column 11: Net Price (NETPR)
  * CFIELDNAME links this amount field to its currency key.
  * ---------------------------------------------------------------
  CLEAR gs_fcat.
  gs_fcat-col_pos    = 11.
  gs_fcat-fieldname  = 'NETPR'.
  gs_fcat-tabname    = 'GT_SALES_REPORT'.
  gs_fcat-seltext_m  = 'Net Price'.
  gs_fcat-seltext_l  = 'Net Price per Unit'.
  gs_fcat-outputlen  = 15.
  gs_fcat-datatype   = 'CURR'.
  gs_fcat-cfieldname = 'WAERK'.       "Points to currency key field
  gs_fcat-do_sum     = 'X'.           "Enable totals row for price
  APPEND gs_fcat TO gt_fcat.

  * ---------------------------------------------------------------
  * Column 12: Document Currency (WAERK)
  * ---------------------------------------------------------------
  CLEAR gs_fcat.
  gs_fcat-col_pos    = 12.
  gs_fcat-fieldname  = 'WAERK'.
  gs_fcat-tabname    = 'GT_SALES_REPORT'.
  gs_fcat-seltext_m  = 'Currency'.
  gs_fcat-seltext_l  = 'Document Currency'.
  gs_fcat-outputlen  = 5.
  APPEND gs_fcat TO gt_fcat.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form: CONFIGURE_ALV_LAYOUT
*& Description: Configures the visual and functional properties of the
*&              ALV grid via the GS_LAYOUT structure.
*&
*& CUSTOMIZATION:
*&   - ZEBRA = 'X'        : Alternating row colors for readability
*&   - COLWIDTH_OPTIMIZE   : Auto-fit all columns to content width
*&   - SEL_MODE           : Row selection mode (A=multi, B=single, D=none)
*&   - TOTALS_TEXT        : Custom label for the totals row
*&   - DETAIL_POPUP       : Shows detail popup on row double-click
*&   - CELL_MERGE         : Merges repeated key-column values
*&---------------------------------------------------------------------*

FORM configure_alv_layout.

  CLEAR gs_layout.

  * Zebra striping: alternate row background colors for readability
  gs_layout-zebra              = 'X'.

  * Optimize all column widths to fit the maximum content length
  gs_layout-colwidth_optimize  = 'X'.

  * Allow multi-row selection (A = full row select with checkboxes)
  gs_layout-sel_mode           = 'A'.

  * Custom label text for the totals/subtotals footer row
  gs_layout-totals_text        = 'Report Total'.

  * Enable a detail popup on double-click (shows all fields in popup)
  gs_layout-detail_popup       = 'X'.

  * Box (header info line) text shown above the grid
  gs_layout-box_tabname        = 'GT_SALES_REPORT'.

  * Suppress the ALV standard toolbar buttons that are not applicable
  " gs_layout-no_toolbar = 'X'.     "Uncomment to hide entire toolbar
  " gs_layout-no_headers = 'X'.     "Uncomment to hide column headers

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form: DISPLAY_ALV_GRID
*& Description: Calls the standard SAP Function Module
*&              REUSE_ALV_GRID_DISPLAY to render the output table
*&              GT_SALES_REPORT as an interactive ALV grid.
*&
*&              Key parameters:
*&   I_CALLBACK_PROGRAM    : Enables callbacks (TOP-OF-PAGE, hotspot)
*&   I_CALLBACK_TOP_OF_PAGE: Subroutine for custom report header
*&   I_CALLBACK_USER_COMMAND: Subroutine for toolbar/hotspot events
*&   IS_LAYOUT             : Layout settings from GS_LAYOUT
*&   IT_FIELDCAT           : Field catalog from GT_FCAT
*&   I_SAVE                : Allow layout variant save (A = all users)
*&   IT_TABLE              : The internal table to display
*&
*& CUSTOMIZATION: To handle hotspot clicks and navigation to VA03, add
*&   a FORM user_command and wire it to I_CALLBACK_USER_COMMAND.
*&---------------------------------------------------------------------*

FORM display_alv_grid.

  * Confirm we have rows to display
  DESCRIBE TABLE gt_sales_report LINES gv_lines.

  IF gv_lines = 0.
    MESSAGE 'Data selection complete but the output table is empty.' TYPE 'S'
            DISPLAY LIKE 'W'.
    RETURN.
  ENDIF.

  * ---------------------------------------------------------------
  * Call REUSE_ALV_GRID_DISPLAY from Function Group SLVC_FULLSCREEN
  * ---------------------------------------------------------------
  CALL FUNCTION 'REUSE_ALV_GRID_DISPLAY'
    EXPORTING
      i_callback_program       = gv_repid          "Program for callbacks
      i_callback_top_of_page   = 'PRINT_REPORT_HEADER'  "TOP-OF-PAGE form
      i_callback_user_command  = 'USER_COMMAND'    "Hotspot/button handler
      is_layout                = gs_layout         "Grid layout settings
      it_fieldcat              = gt_fcat            "Field catalog
      i_save                   = 'A'               "Save layout for all users
      i_default                = 'X'               "Mark as default variant
      i_grid_title             = gc_report_title   "Grid title bar text
    TABLES
      t_outtab                 = gt_sales_report   "Data to display
    EXCEPTIONS
      program_error            = 1
      OTHERS                   = 2.

  IF sy-subrc <> 0.
    MESSAGE ID sy-msgid TYPE sy-msgty NUMBER sy-msgno
            WITH sy-msgv1 sy-msgv2 sy-msgv3 sy-msgv4.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form: PRINT_REPORT_HEADER
*& Description: Renders a formatted report header at the top of the
*&              ALV output page. This is called by the ALV framework
*&              via the I_CALLBACK_TOP_OF_PAGE parameter.
*&
*&              Uses REUSE_ALV_COMMENTARY_WRITE to output formatted
*&              text lines at the top of the ALV grid display.
*&
*& CUSTOMIZATION: Modify the IT_LISTHEADER table entries to add or
*&              change header rows. Types available:
*&   'H' = Heading (large bold text, centered)
*&   'S' = Selection text (left key / right value pair)
*&   'A' = Action (right-aligned text)
*&---------------------------------------------------------------------*

FORM print_report_header.

  DATA: lt_header  TYPE slis_t_listheader,
        ls_header  TYPE slis_listheader,
        lv_date    TYPE char10,
        lv_time    TYPE char8,
        lv_lines   TYPE char10.

  CLEAR lt_header.
  REFRESH lt_header.

  * Format current date and time for display
  WRITE sy-datum TO lv_date.
  WRITE sy-uzeit TO lv_time.
  WRITE gv_lines TO lv_lines LEFT-JUSTIFIED.

  * ---------------------------------------------------------------
  * Row 1: Report Title (Type H = Heading)
  * ---------------------------------------------------------------
  CLEAR ls_header.
  ls_header-typ  = 'H'.
  ls_header-info = 'KIIT University - SAP ABAP Project'.
  APPEND ls_header TO lt_header.

  * ---------------------------------------------------------------
  * Row 2: Report Subtitle (Type H)
  * ---------------------------------------------------------------
  CLEAR ls_header.
  ls_header-typ  = 'H'.
  ls_header-info = 'Sales Order Tracking & Material Status Report (SD / MM)'.
  APPEND ls_header TO lt_header.

  * ---------------------------------------------------------------
  * Row 3: Company / System Information (Type S = Selection)
  * ---------------------------------------------------------------
  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'Company     :'.
  ls_header-info = 'XYZ Manufacturing Pvt. Ltd.'.
  APPEND ls_header TO lt_header.

  * ---------------------------------------------------------------
  * Row 4: Report Run Details (Type S)
  * ---------------------------------------------------------------
  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'Run By      :'.
  ls_header-info = sy-uname.
  APPEND ls_header TO lt_header.

  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'Run On      :'.
  ls_header-info = lv_date.
  APPEND ls_header TO lt_header.

  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'Time        :'.
  ls_header-info = lv_time.
  APPEND ls_header TO lt_header.

  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'System      :'.
  ls_header-info = sy-sysid.
  APPEND ls_header TO lt_header.

  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'Client      :'.
  ls_header-info = sy-mandt.
  APPEND ls_header TO lt_header.

  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'Language    :'.
  ls_header-info = sy-langu.
  APPEND ls_header TO lt_header.

  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'Total Rows  :'.
  ls_header-info = lv_lines.
  APPEND ls_header TO lt_header.

  * ---------------------------------------------------------------
  * Row 5: Filter Summary (Type A = Action/annotation)
  * ---------------------------------------------------------------
  CLEAR ls_header.
  ls_header-typ  = 'A'.
  ls_header-info = 'Report Program: ZKIRB_SD_MM_SALES_TRACKING | Tables: VBAK, VBAP, MAKT'.
  APPEND ls_header TO lt_header.

  * ---------------------------------------------------------------
  * Call standard ALV function to write the header lines
  * ---------------------------------------------------------------
  CALL FUNCTION 'REUSE_ALV_COMMENTARY_WRITE'
    EXPORTING
      it_list_commentary = lt_header.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form: USER_COMMAND
*& Description: Handles user interactions with the ALV grid, such as
*&              toolbar button clicks and hotspot navigation.
*&              This form is registered via I_CALLBACK_USER_COMMAND.
*&
*&              Standard ALV command codes:
*&   '&IC1'  = Left double-click (hotspot)
*&   '&DATA_CHANGED' = Editable cell change
*&   Custom function codes from I_SET_PF_STATUS toolbar
*&
*& CUSTOMIZATION: Add CASE branches for custom toolbar buttons here.
*&              To navigate to VA03, call CALL TRANSACTION 'VA03'.
*&---------------------------------------------------------------------*

FORM user_command USING pv_ucomm    TYPE sy-ucomm
                        ps_selfield TYPE slis_selfield.

  DATA: ls_selected_row TYPE ty_sales_order_report.

  CASE pv_ucomm.

    * Handle hotspot click (left single-click on VBELN hotspot field)
    WHEN '&IC1'.

      IF ps_selfield-fieldname = 'VBELN'.

        * Read the selected row from the output table
        READ TABLE gt_sales_report INTO ls_selected_row
                                   INDEX ps_selfield-tabindex.

        IF sy-subrc = 0 AND ls_selected_row-vbeln IS NOT INITIAL.

          * ---------------------------------------------------------------
          * Navigate to standard Sales Order Display transaction VA03
          * Passing the selected VBELN via SET PARAMETER.
          * ---------------------------------------------------------------
          SET PARAMETER ID 'AUN' FIELD ls_selected_row-vbeln.

          CALL TRANSACTION 'VA03'
            AND SKIP FIRST SCREEN.

        ENDIF.

      ENDIF.

  ENDCASE.

ENDFORM.

*&---------------------------------------------------------------------*
*& END OF PROGRAM: ZKIRB_SD_MM_SALES_TRACKING
*&---------------------------------------------------------------------*
*& NOTES FOR PROJECT REPORT:
*&
*& 1. TEXT SYMBOLS: In SE38, go to Goto > Text Elements > Text Symbols
*&    and create:
*&      001 = 'Sales Order Selection Criteria'
*&      002 = 'Additional Filter Options'
*&
*& 2. TRANSACTION CODE: Assign via SE93 to a custom T-code such as
*&    ZKIRB_SOTRACK for end-user access.
*&
*& 3. AUTHORIZATION: Add AUTHORITY-CHECK for objects S_TCODE (VA03)
*&    and M_BEST_BSA (Material) in INITIALIZATION or AT SELECTION-SCREEN
*&    for production-grade security.
*&
*& 4. TESTING: Test in SE38 by pressing F8. Use a development client
*&    with sample sales order data. Check SU3 that user language
*&    matches MAKT entries (e.g., EN for English descriptions).
*&
*& 5. ALV VARIANTS: After first run, use the Save Layout button in the
*&    ALV toolbar to save a display variant. Set as default for end users.
*&---------------------------------------------------------------------*
