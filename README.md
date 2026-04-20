# README: Sales Order & Material Tracking Report (ZKIRB_SD_MM_SALES_TRACKING)

## Project Overview
This project is a custom SAP ABAP report developed as part of the KIIT SAP Project Work. It focuses on the **Sales and Distribution (SD)** and **Materials Management (MM)** functional areas by creating a **Sales Order Tracking & Material Status Report**. The program provides a unified view of sales document headers, items, and material descriptions using the ALV (ABAP List Viewer) framework.

## Functional Features
* **Consolidated Reporting**: Merges data from `VBAK` (Header), `VBAP` (Item), and `MAKT` (Material Description) into a single, searchable list.
* **Interactive Hotspot**: Users can click on a Sales Document number to automatically navigate to the standard display transaction `VA03` using the `SET PARAMETER ID 'AUN'` logic.
* **Multi-lingual Intelligence**: Automatically fetches material descriptions based on the user's login language (`SY-LANGU`).
* **Enhanced ALV Interface**: Includes zebra row shading, column-width optimization, and automatic totals for quantity and price fields.
* **User Safety**: Prevents full table scans by requiring specific filters on the selection screen.

## Technical Architecture
The program is built using a modular event-driven approach as outlined in the design documentation:
* **Data Retrieval**: Employs an `INNER JOIN` for sales data and the `FOR ALL ENTRIES` pattern for material descriptions to maximize database performance.
* **Search Optimization**: Uses `BINARY SEARCH` during the internal table merge process to ensure $O(\log n)$ performance.
* **Validation Layer**: The `AT SELECTION-SCREEN` block ensures that the program is not executed with zero filters.
* **Callback Routines**: Implements `I_CALLBACK_TOP_OF_PAGE` for custom headers and `I_CALLBACK_USER_COMMAND` for navigation logic.

## System Requirements
* **Tables Used**: `VBAK`, `VBAP`, `MAKT`.
* **Environment Compatibility**: SAP ECC or S/4HANA environments.

## Installation Steps
1. **Code Deployment**: Use transaction **SE38** to create report `ZKIRB_SD_MM_SALES_TRACKING` and paste the generated source code.
2. **Text Elements**: Define Text Symbols `001` and `002` via *Goto -> Text Elements -> Text Symbols* to handle UI labels and headers.
3. **Activation**: Activate the program and its components using **Ctrl+F3**.
4. **Transaction Setup**: Optionally assign the report to a custom transaction code in **SE93** for end-user deployment.

## Usage
1. Execute the report via **SE38** or a custom transaction.
2. Enter the Sales Document, Date, or Material filter criteria.
3. Execute (**F8**) to view the ALV Grid.
4. Use the ALV toolbar for sorting, filtering, or exporting to Excel.